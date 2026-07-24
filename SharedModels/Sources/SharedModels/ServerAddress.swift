// ServerAddress.swift: single source of truth for the backend host/port, shared by both the
// server (what it binds to) and the client (what it calls).

public enum ServerAddress {
    public static let host = "127.0.0.1"
    public static let port = 8080
}
