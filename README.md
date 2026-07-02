# mrcon

`mrcon` is a SwiftUI iOS app for managing RCON server profiles and sending remote console commands from a saved profile list.

## Features

- Save multiple RCON server profiles with SwiftData.
- Store RCON passwords in Keychain instead of the profile database.
- Connect to Minecraft Java, Source, and Factorio RCON servers.
- Use default ports where available, or set a custom RCON port.
- Send commands from a focused console command bar.
- View a timestamped transcript of connection events, commands, responses, and errors.
- Clear transcripts and disconnect active sessions from the console toolbar.
- Render Minecraft legacy formatting codes in server responses.

## Requirements

- Xcode with the iOS 26.2 SDK.
- An iOS 26.2 simulator or device.
- A reachable RCON server with RCON enabled.

The project currently targets iOS 26.2 and uses SwiftUI, SwiftData, Observation, Network, and Keychain Services.

## Getting Started

1. Open `mrcon.xcodeproj` in Xcode.
2. Select the `mrcon` scheme.
3. Choose an iOS simulator or device.
4. Build and run.
5. Add a server profile with a name, host, server type, optional custom port, and optional password.
6. Select the profile, connect, and send RCON commands from the console.

Saved passwords are optional. If a profile has no saved password, the console asks for one before connecting.

## Server Notes

### Minecraft Java

The default RCON port is `25575`. Enable RCON in `server.properties` with settings such as:

```properties
enable-rcon=true
rcon.port=25575
rcon.password=your-password
```

### Source

The default RCON port is `27015`. Configure the server's RCON password and make sure the port is reachable from the device running the app.

### Factorio

Factorio does not have a built-in default in the app. Enter the configured RCON port manually.

## Development

Build from the command line:

```sh
xcodebuild -project mrcon.xcodeproj -scheme mrcon -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.2' build
```

Run tests:

```sh
xcodebuild -project mrcon.xcodeproj -scheme mrcon -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.2' test
```

The test target covers RCON packet encoding/parsing, packet matching and storage, session behavior, Minecraft formatting, and server profile defaults.

## Security

RCON sends credentials and commands as plaintext. Use a trusted network, VPN, or tunnel when connecting to a server.
