# Osmium Windows Client

This is the customer-facing Windows application. It is intentionally separate from `Osmium.App`, which remains the Host/Controller application.

The first milestone provides an independent WinUI shell with Shop, Run, and Connect navigation plus a ZoneXz API client. The next milestone will connect the existing Windows native remote engine and session window, then add account/authentication, live device status, checkout, rental history, and automatic connection credentials.

Build with the repository workflow `Build Windows Client.yml` for `win-x64` or `win-arm64`.
