import Foundation
import HueGame

/// Small things kept on this device between launches.
struct Store {
  enum Key: String { case device, match, scorebook, colorOrder, nameOrder, playsSounds }

  let defaults: UserDefaults

  func load<Value: Decodable>(_ key: Key, as type: Value.Type) -> Value? {
    guard let data = defaults.data(forKey: key.rawValue) else { return nil }
    return try? JSONDecoder().decode(type, from: data)
  }

  func save(_ value: (some Encodable)?, as key: Key) {
    guard let value, let data = try? JSONEncoder().encode(value) else {
      defaults.removeObject(forKey: key.rawValue)
      return
    }
    defaults.set(data, forKey: key.rawValue)
  }
}
