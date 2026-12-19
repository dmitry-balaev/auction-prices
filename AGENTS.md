# AuctionPrices

Addon for WoW Forever. Sources live in `AuctionPrices/`.

## Identifying game version

`Interface: 16001` and `AllowLoadGameType: camelot` are WoW Forever 1.60.1. Its addon API is the mainline `C_*` API for that interface.

Before calling a function, registering an event, or copying a snippet, look it up for interface 16001. Use the signature and the event name from there:

- https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes
- https://wowaddons.gg/forever-api.md

A retail or classic page is the wrong source for this addon. If the Forever page has the function, call it as documented there.

## Copy the addon after every change

After any change under `AuctionPrices/`, copy it into the game client before finishing. Do not ask the user to copy it.

Run from the repository root:

```bash
npm run copy
```

That runs `scripts/copy-to-wow.js`, which reads `wow-path.local` and rsyncs `AuctionPrices/` into the client's `Interface/AddOns/AuctionPrices/`.

If the copy fails, say why and stop. The user still reloads the UI in game with `/reload`.
