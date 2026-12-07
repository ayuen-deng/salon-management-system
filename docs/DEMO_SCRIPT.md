# Mzuri Unisex Salon (Mbarara) — Live Owner Demo Script

**Target Audience:** Owner (Salon Owner)
**Presenter:** ayuen-deng  
**Duration:** 30–40 Minutes  
**Devices Required:**
- **Laptop 1 (Manager / Manager & Receptionist / Receptionist):** Chrome browser open at `http://localhost:3000/reception` and tab with `/manager`.
- **Phone (Owner / Owner):** Mobile viewport at `http://localhost:3000/owner` or owner login screen.
- **Tablet / Secondary Display (Salon Counter):** Browser open at `http://localhost:3000/reception#tablet` (Customer mirror).
- **Wall Display / TV:** Browser open at `http://localhost:3000/tv` (Customer-facing queue display).

---

## Pre-Demo Prep (5 Minutes Before)

Use the dedicated staging deployment for this walkthrough. Create only synthetic records through authenticated application workflows. Do not use legacy direct-database seed/reset utilities; those are disabled. Confirm the staging target before signing in.

Confirm all 4 demo devices are connected to the salon Wi-Fi or hotspot and loaded on their respective entry URLs.

---

## Act 1: The Owner's Perspective (Kampala / Phone) — 8 Minutes

### 1.1 Owner Sign-In
1. Hand the smartphone to Owner or show the mobile screen.
2. Navigate to `/login`.
3. Enter the username and PIN for a staging Owner account provisioned through the application. The server determines the role from the account.
4. Tap **Sign in**.
5. *Point out:* Instant redirect to the **Owner Monitor**, perfectly scaled for a 390px mobile screen with clean card layout and collapsible bottom drawer.

### 1.2 Live Morning State
- Show the top stat cards:
  - **Revenue:** UGX 0 (Day freshly opened)
  - **Verified Split:** 0%
  - **Salon Activity:** 0 Served (Day just started at 08:00 AM)
  - **Staff on Floor:** 6 of 6 Present (Manager, Receptionist, Staff A, Staff B, Staff C, Staff D)
- *Emphasize:* "Owner, whether you are in Kampala or travelling, this phone view is connected directly to your Mbarara salon database in real time. No manual phone calls asking 'how much have we made today?'"

---

## Act 2: The Walkthrough — Customer A's Saturday Journey — 15 Minutes

### 2.1 Customer Check-in at Reception (Laptop 1 & Counter Tablet)
1. Switch to Reception view (`/reception`).
2. Show the **Check-in Form**:
   - Use a synthetic test name and a reserved/non-routable test phone value accepted by the form.
   - Service selection: **Wash & Set** + **Braiding (Knotless)**
3. Tap **Check In Customer A**.
4. *Observe Multi-Device Realtime Update:*
   - Reception queue immediately shows ticket **A01**.
   - Customer Tablet (`/reception#tablet`) shows Customer A's name, ticket code **A01**, and estimated wait time.
   - Wall TV (`/tv`) dings and shows Ticket A01 in the Waiting column.
   - Owner Phone (`/owner`) updates Salon Activity: "1 Waiting".

### 2.2 Customer A in Service (Staff Station)
1. Open Staff View (`/staff`) signed in as a staging staff account provisioned through the application.
2. Staff A sees Customer A at the top of her queue.
3. Staff A clicks **Start Service** (Shampoo & Hair Wash).
4. Customer A moves to **In Service** across all screens (TV, Tablet, Reception, Owner).
5. 20 minutes later (simulated), Staff A clicks **Complete Service**.
6. The system transitions Customer A to the second service in sequence (Braiding assigned to Staff B).

### 2.3 Edge Case 1: The Wash-to-Blow-dry Wait
- Show that when Customer A finishes shampooing but Staff B is finishing another customer, the ticket displays in the **Waiting for Next Step** state.
- Explain: "The system tracks wait time between multiple stylists so no client gets forgotten in the dryer chair."

---

## Act 3: Manager Controls & Edge Cases — 10 Minutes

### 3.1 Edge Case 2: Walkout / Abandonment
1. Check in a walk-in client (e.g. `Customer B`, Haircut).
2. Customer B decides he cannot wait and leaves.
3. In Reception/Manager Queue, click **Mark Walkout / Abandon**.
4. Prompt asks for reason: Select *"Client could not wait"*.
5. Explain: "This does not erase the record. It logs the abandonment reason in the daily audit report so we know how much business we lose to long wait times."

### 3.2 Edge Case 3: Price Dispute & Manager Discount Approval
1. At checkout, Customer A requests a special discount of UGX 8,000 (exceeding receptionist's UGX 5,000 limit).
2. Receptionist requests manager approval.
3. Switch to Manager view (`/manager`).
4. The **Approvals Inbox** badges "1 Pending".
5. Manager clicks **Approve**.
6. Checkout total updates to reflect the approved discount, and an audit trail entry is generated.

### 3.3 Payment & Verification
1. For a demo, record only a synthetic cash payment using the supported app workflow.
2. Do not use a real mobile-money transaction or reference in staging.
3. Ticket prints receipt / releases Customer A.
4. On Owner Phone:
   - Total Revenue updates to UGX 120,000.
   - MoMo split updates.

---

## Act 4: The Paper Safety Net & Day Close — 7 Minutes

### 4.1 Paper Safety Net (Power / Internet Outage)
1. Navigate to `/print`.
2. Show pre-printed operational forms:
   - Walk-in Intake Sheets
   - Service Station Traveler Cards
   - Daily Cash & MoMo Reconciliation Sheet
3. Switch back to `/reception#paper`:
   - Click **Enter from Paper**.
   - Show how a receptionist can back-enter 10 tickets in 3 minutes after power returns with original timestamps.

### 4.2 Two-Step Day Close & Accidental Close Undo
1. In Manager View (`/manager`), click **Begin Day Close**.
2. Physical cash count prompt: Enter counted cash (e.g. `170,000 UGX`).
3. Click **Confirm Day Close & Lock Snapshot**.
4. The day is now locked. No new tickets can be added.
5. *Edge Case:* "What if Manager closed by accident while one client was still in the chair?"
6. Click **Undo Day Close** (with manager reason prompt).
7. The day reopens cleanly with an audit log record explaining the reopen.

---

## Act 5: Q&A & Wrap-Up

1. Explain that mobile-money statements are reconciled manually; the app does not send SMS/WhatsApp or submit URA e-invoices.
2. Describe only behavior verified in the deployed staging environment. Do not claim a live integration or database status without current evidence.
3. Walk through the questions in `docs/OWNER_DECISIONS.md`.
