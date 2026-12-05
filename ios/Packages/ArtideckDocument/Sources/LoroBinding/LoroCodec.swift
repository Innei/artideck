import ArtideckKit

public struct LoroCodec {
  public var atomic: (String) -> Bool
  public var prepare: (JSONValue, String?) -> JSONValue
  public var restore: (JSONValue) -> JSONValue

  public init(
    atomic: @escaping (String) -> Bool = { _ in false },
    prepare: @escaping (JSONValue, String?) -> JSONValue = { node, _ in node },
    restore: @escaping (JSONValue) -> JSONValue = { $0 }
  ) {
    self.atomic = atomic
    self.prepare = prepare
    self.restore = restore
  }
}
