import ArtideckKit
import Foundation
import Security

struct KeychainTokenStore: TokenStore {
  private let service = "app.innei.artideck.cloud"
  private let account = "app-token"

  func load() -> AppAccount? {
    var query = base
    query[kSecReturnData as String] = true
    query[kSecMatchLimit as String] = kSecMatchLimitOne
    var item: CFTypeRef?
    guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
    return try? JSONDecoder().decode(AppAccount.self, from: data)
  }

  func save(_ value: AppAccount) throws {
    let data = try JSONEncoder().encode(value)
    let update = [kSecValueData as String: data]
    let status = SecItemUpdate(base as CFDictionary, update as CFDictionary)
    if status == errSecItemNotFound {
      var insert = base
      insert[kSecValueData as String] = data
      insert[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
      try check(SecItemAdd(insert as CFDictionary, nil))
    } else {
      try check(status)
    }
  }

  func clear() throws {
    let status = SecItemDelete(base as CFDictionary)
    if status != errSecItemNotFound { try check(status) }
  }

  private var base: [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
    ]
  }

  private func check(_ status: OSStatus) throws {
    guard status == errSecSuccess else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
  }
}
