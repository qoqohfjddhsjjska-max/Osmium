# Investigation notes

Sources:
- Official Osmium repository: https://github.com/OsmiumRemote/Osmium
- TrueMoney library: https://github.com/pichxyaponn/tw-angpao
- ZoneXz production: https://zonexzpay-rfksgqt2.manus.space

Findings (2026-12-19):
- Official Windows WinUI app is `src/Osmium.App/Osmium.App.csproj` and upstream `origin/master` was at commit `6cd34d7` during inspection. It targets `net10.0-windows10.0.26100.0`, uses Windows App SDK 2.7, `WindowsPackageType=None`, self-contained publish, and references `Osmium.Core`/`Osmium.Update`.
- Official app contains the real WinUI shell (`src/Osmium.App/MainWindow.xaml`), lifecycle (`App.xaml.cs`, `Program.cs`), RemoteConnectPage and RemoteSessionWindow, and calls `App.Engine.Coordinator.ConnectToRemoteAsync(targetId, accessCode, ...)`. It already supports remote session input/keyboard/mouse through the official engine.
- The earlier `src/Osmium.Client` project was custom and is not the official Windows app. It should not be the base for the final customer client.
- Official build workflow is `.github/workflows/Build and Package.yml`; it builds native engine then `src/Osmium.App`, verifies `Osmium.exe` and native runtime files, and packages the official app.
- ZoneXz TrueMoney issue found: `server/payment.ts` previously split voucher codes using `?v=` and `/^[0-9A-Za-z]+/`, truncating hashes containing `_` and failing URLs with extra query parameters. Fixed in checkpoint commit `04fbf4b` and tests pass. Published via WebDev operation `wdo_dd36e0addf79128917d14cb3` (deploy id `73311108`), publication was accepted; final background result still pending at time of note.
- Current ZoneXz flow: POST `/api/orders/:id/truemoney` calls `claimTrueMoneyOrder`, then server-side TrueMoney redeem, compares received amount to order total; sufficient amount => paid, insufficient/error => invalid or awaiting_review. Never expose receiver/token secrets.
