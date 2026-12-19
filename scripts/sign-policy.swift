import CryptoKit
import Foundation
import Security
import LocalAuthentication

// Maintainer tool. Always run from the project root using a trusted local build.
let fm = FileManager.default
let arguments = Array(CommandLine.arguments.dropFirst())
let pub = URL(fileURLWithPath:"policy/ed25519.pub")
let json = URL(fileURLWithPath:"policy/compatibility.json")
let signed = URL(fileURLWithPath:"edge/public/v2/policy.json")
let payload = try Data(contentsOf:json)
let keyID = "io.github.LaokeQwQ.QuartzField.policy.v1"

func fail(_ reason:String) -> Never {
    FileHandle.standardError.write(Data((reason+"\n").utf8))
    exit(1)
}

func key(create:Bool) -> Curve25519.Signing.PrivateKey {
    let identity: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: keyID,
        kSecAttrAccount as String: "manifest-signer"
    ]
    if create {
        guard !fm.fileExists(atPath:pub.path), !fm.fileExists(atPath:signed.path) else { fail("Refusing to replace the trust root.") }
        let k = Curve25519.Signing.PrivateKey()
        var add = identity
        add[kSecAttrLabel as String] = "QuartzField policy signing (Ed25519)"
        add[kSecAttrSynchronizable as String] = false
        add[kSecValueData as String] = k.rawRepresentation
        let code = SecItemAdd(add as CFDictionary,nil)
        guard code == errSecSuccess else { fail("Keychain add failed: \(code)") }
        return k
    }
    var query = identity
    query[kSecReturnData as String] = true
    let context = LAContext()
    context.interactionNotAllowed = true
    query[kSecUseAuthenticationContext as String] = context
    var result: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary,&result)
    guard status == errSecSuccess,let raw=result as? Data,
          let k = try? Curve25519.Signing.PrivateKey(rawRepresentation:raw) else { fail("Signing key unavailable: \(status)") }
    return k
}

struct Envelope: Codable { let payload: Data; let signature: Data }
if arguments == ["--verify"] {
    let doc = try JSONDecoder().decode(Envelope.self,from: Data(contentsOf:signed))
    let keyData = try String(contentsOf:pub,encoding:.utf8).trimmingCharacters(in:.whitespacesAndNewlines)
    guard let publicKey = Data(base64Encoded:keyData),
          let verifier = try? Curve25519.Signing.PublicKey(rawRepresentation:publicKey),
          verifier.isValidSignature(doc.signature,for:doc.payload),doc.payload == payload else { fail("Verification failed.") }
    print("Verified compatibility policy.")
} else {
    guard arguments == ["--create"] || arguments == ["--sign"] else { fail("Use --create, --sign or --verify.") }
    let k = key(create:arguments == ["--create"])
    let pk = k.publicKey.rawRepresentation.base64EncodedString()
    if arguments == ["--create"] { try (pk+"\n").write(to:pub,atomically:true,encoding:.utf8) }
    guard try String(contentsOf:pub,encoding:.utf8).trimmingCharacters(in:.whitespacesAndNewlines) == pk else { fail("Key mismatch.") }
    let envelope = Envelope(payload:payload, signature:try k.signature(for:payload))
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys,.withoutEscapingSlashes]
    try encoder.encode(envelope).write(to:signed,options:.atomic)
    print("Wrote signed policy.")
}
