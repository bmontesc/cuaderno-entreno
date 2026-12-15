import Foundation
import Security

/// El correo y la contraseña de COROS se guardan solo en el llavero del iPhone.
struct Keychain {
    var service = "com.bmontesc.cuaderno.coros"

    struct Credentials: Equatable {
        var email: String
        var password: String
        var region: CorosClient.Region
    }

    func load() -> Credentials? {
        var query = base
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data,
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: String],
              let email = dict["email"], let password = dict["password"]
        else { return nil }
        return Credentials(email: email, password: password,
                           region: CorosClient.Region(rawValue: dict["region"] ?? "") ?? .eu)
    }

    func save(_ c: Credentials) throws {
        let data = try JSONSerialization.data(withJSONObject: [
            "email": c.email, "password": c.password, "region": c.region.rawValue,
        ])
        delete()
        var item = base
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(item as CFDictionary, nil)
        guard status == errSecSuccess else { throw KeychainError(status: status) }
    }

    func delete() { SecItemDelete(base as CFDictionary) }

    private var base: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: "coros"]
    }
}

struct KeychainError: Error { var status: OSStatus }
