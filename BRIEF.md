# CTO brief

**What it is:** a learning exercise — a todo app split into three Swift
packages (shared models, Hummingbird API, SwiftUI client) to practice
contract-sharing and Swift 6 concurrency.

**What it cost:** a few hours; in-memory storage; no auth; no persistence;
no deployment config.

**What it cannot do:** survive a restart (data is in-memory only), run on
iOS (client targets macOS), handle more than one server process (state
lives in a single actor, not a database), or authenticate a user. It is not
a service anyone should deploy — it is a worked example. See
[README.md](README.md) for the reasoning behind every one of those calls.
