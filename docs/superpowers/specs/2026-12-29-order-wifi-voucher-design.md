# Order Wi-Fi Voucher (`kind: 'wifi_time'`) — Design Spec

## Intent
Allow cashiers/owners on `shop.aranestech.com` and the **AranesTech Vendor POS** app to generate a **single-use Wi-Fi voucher** (`WF-XXXXXX`) on demand for an order that requests Wi-Fi. Redeeming the code uses the existing `remote.aranestech.com` Voucher System, but grants time **directly to the customer's device via `hsGrantTime` (Add Time)** instead of crediting AranesTech Wallet (`₱0` impact on Wallet / GCash accounting).

## Approaches Considered
- **Approach 1 (Chosen) — Unified Voucher System (`kind: 'wifi_time'`) + Instant `hsGrantTime` on Redeem:** Reuses `VOUCHERS_KEY`, locking, expiry, brute-force rate limits, and voiding. Works both on `wifi.html` (walk-in, no login) and `suki-dashboard.html` (Suki / WifiNow PayLater). Zero stray users on MikroTik.
- **Approach 2 — Direct MikroTik Hotspot User (`username = code`):** Rejected because it bypasses the existing Suki Dashboard redeem box, leaves unused users in RouterOS, and fails on MAC-only PisoWiFi logins.

## Key Rules & Anti-Abuse
- **Separate on-demand thermal slip:** The normal **Acknowledgement Receipt** stays clean (no Wi-Fi voucher printed unless requested).
- **1 voucher per order:** Re-opening returns the existing code with a Reprint button.
- **Max 180 minutes (3 hrs) per order** (quick picks: `30m`, `60m`, `120m`, or store default).
- **7-day expiry, single-use.**
- **Auto-void on order cancellation** (best-effort; only if voucher is still `active`).
- **Router-failure rollback:** If `hsGrantTime` fails during redeem, the voucher reverts to `active` so the customer never loses their code.

## Redemption Paths
1. **`public/wifi.html` (Captive Portal, no login):** `POST /api/hotspot/voucher/redeem` with `{ code, key, mac }` → verifies `kind === 'wifi_time'`, router match, and device presence → `hsGrantTime` → auto-connect button.
2. **`pages/suki-dashboard.html` (Suki / WifiNow PayLater):** `POST /api/suki/voucher/redeem` branches on `voucher.kind === 'wifi_time'` → `hsGrantTime` (never calls `mutateOpWallet`). Existing Wallet vouchers (`AT-XXXXXX`) remain unchanged.

## Separate 58mm Slip Format
```text
      [STORE NAME]
     WIFI VOUCHER SLIP
     Order #ORD-1042
--------------------------------
        WF-482913
       Time: 60 mins
--------------------------------
  Connect to Store Wi-Fi, then
  redeem on WiFi Portal or Suki
  Exp: Jan 5, 2027 (Single-use)
```
