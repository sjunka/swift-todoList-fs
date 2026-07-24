// ServerConfig.swift: the base URL the client calls, built from the shared server address.

import Foundation
import SharedModels

enum ServerConfig {
    static let baseURL = URL(string: "http://\(ServerAddress.host):\(ServerAddress.port)")!
}
