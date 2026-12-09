# Nyrex — Module: Finance

> "Where is my money going, and what do I owe?" — budgets, transactions, debts and savings inside the workspace.
> Decisions: D-003, D-010, D-014, D-017, D-018, D-020, D-036 (overlapping budgets), D-037 (card balance), D-038 (planned per occurrence), D-039 (Home), D-040 (forms, storage, AAD, rates, budget spent).

---

## 1. Principles

1. **No judgment.** Report and project; never call the user good or bad with money. No celebrations, no confetti.
2. **Minimal friction.** Recording a transaction takes ≤2 actions from anywhere (`⌘E`).
3. **One question per screen.**
4. **Native integration.** Same shell, shortcuts and components as every module.
5. **Operational tone.** The wizard feels like configuring a system; a debt detail reads like a technical spec.

Display rules: every amount uses `NxMoneyDisplay` (mono, tabular figures, locale-aware via `intl`). Semantic colors only for financial status. Amounts are stored as **integer minor units** (cents) + ISO currency code — never floating point.

## 2. Entities & data model

All user fields are in the encrypted payload (`architecture/security.md` §3).

| Entity | Fields |
|--------|--------|
| **Category** | `name`, `icon` (Lucide name), `color`, `kind: expense \| income`. User-scoped, shared by all budgets. Seeded: Housing, Food, Transport, SaaS, Entertainment, Health, Other, Salary. |
| **BudgetTemplate** | `name`, `currency`, `period_type`, `items[]` (item definitions without spent data). |
| **Budget** | `name`, `period_type: monthly \| biweekly \| custom`, `start_date`, `end_date`, `currency`, `expected_income`, `income_source?`, `status: active \| closed`, `template_id?`. At most one `active` budget per overlapping period. |
| **BudgetItem** | `budget_id`, `name`, `category_id`, `planned_amount`, `frequency: monthly \| weekly \| one_time`, `due_day?`, `is_active` (toggle), `default_payment_method?`, `debt_id?`, `savings_id?`. `spent` is **computed** from transactions, never stored. |
| **Transaction** | `amount` (negative = expense), `currency`, `date`, `category_id`, `budget_item_id?`, `payment_method?`, `note?`, `debt_id?` (when it is a debt payment), `capital_part?`, `interest_part?`, `savings_id?` (contribution). |
| **Debt** | Common: `name`, `kind: credit_card \| bank_loan \| personal_loan`, `currency`, `status: active \| paid \| archived`. Per kind below. Balance is computed from the original amount and payments. |
| **SavingsAccount** | `name`, `goal_amount`, `goal_date?`, `monthly_contribution?`. Balance and history computed from transactions with `savings_id`. |
| **PaymentMethod** | `label` (e.g. `Debit Card · 4521` — last 4 digits only; full numbers belong in the Vault). |

**Debt details by kind:**

| Kind | Fields |
|------|--------|
| `credit_card` | `credit_limit`, `apr`, `cash_advance_rate?`, `grace_days?`, `cutoff_day`, `due_day`, `min_payment` |
| `bank_loan` | `loan_type: auto \| personal \| mortgage \| other`, `original_amount`, `interest_rate`, `rate_type: fixed`, `installment_amount`, `total_installments`, `origination_date`, `lender`, `account_last4?` |
| `personal_loan` | `lender`, `original_amount`, `interest_rate` (usually 0), `agreement_note`, `log[]` (dated notes, e.g. "No rush, pay me back when you can") |

Sensitive documents (card numbers, contracts) are **Vault entries** linked to the debt (D-010).

## 3. Screens

### 3.1 Sidebar
Search · `+ New Transaction` (same as `⌘N` here; `⌘E` works everywhere) · active budget selector · `Items` · `Debts` · `Savings` · `Transactions` · sync indicator.

### 3.2 Finance dashboard
3 columns on desktop, stacked on mobile.
- **Hero:** available amount for the active budget (`expected_income − spent`), `NxMoneyDisplay xl`, color by health (§4.3). Sub: `62% utilized` + progress bar.
- **Budget items:** `NxItemCard` per item (icon, name, category · frequency, spent/planned, progress bar, active toggle, `Record` button).
- **Debts** (collapsible): summary per kind, next due dates.
- **Savings** (collapsible): progress toward each goal + estimate `Goal reached in ~7 months` (from monthly contribution).
- Primary action: `Log Transaction`.
- Empty: `No budget configured.` + `Create Budget`.

### 3.3 Budget wizard (modal, max-width 640 px; vertical dots on mobile)
Stepper `Period → Source → Items → Debts → Review`. Active = violet underline, completed = teal check (D-020), future = `#555568`. Step transitions: 150 ms crossfade.

| Step | Content | Continue enabled when |
|------|---------|-----------------------|
| **1 · Period** | Name (placeholder `May 2026`) · period type (Monthly default / Bi-weekly / Custom → start/end pickers) · currency (default from locale) · expected income · income source (optional) | name + income |
| **2 · Source** | 3 radio cards: `Use Template` (dropdown of templates) · `Duplicate Budget` (dropdown of recent budgets + `Adjust amounts by +{n}%` checkbox, default 3 %) · `Start Empty` | always |
| **3 · Items** | Pre-loaded items with toggles. Badges: `Suggested` (violet, present in 2+ recent budgets) · `Recurring` (teal, has matching transactions) · `Linked` (info, tied to debt/savings). Off = 40 % opacity + strikethrough, excluded from total. Inline `Edit` popover (amount, frequency, due day) · `Remove` with undo · `+ Add Custom Item` (name, category, amount, frequency, due day). Footer: live `Total planned`. | always |
| **4 · Debts** | Installments due in the period from active debts, all on by default, expandable (capital/interest, remaining balance, APR). Turning one off shows `This debt payment is due in this period.` Empty: `No active debts.` + `+ Link a Debt`. Footer: `Debt total`. | always |
| **5 · Review** | 3 cards: Expected income (success color) · Total allocations (items + debts + savings) · Available buffer (`amount` + `% of income`, health color). Health indicator (§4.3). Collapsible allocation by category with bars and %. `Create Budget` (primary) | — |

`Create Budget` writes the budget and all its items in one transaction, makes it active, closes the modal and updates the dashboard. `Save as template` checkbox on step 5.

### 3.4 Quick entry (overlay — modal on web, 90vh bottom sheet on mobile)

**Free mode** (`⌘E`, dashboard `Log Transaction`, sidebar):
1. **Amount** — large mono field (48 px), autofocus, currency prefix, quick chips (5 · 10 · 20 · 50 in the budget currency), numeric keypad on mobile. Continue when > 0.
2. **Category** — horizontal chips with icons + `More` (search). Selected: bg `#3D3499`, teal border. If the category maps to one active item: `Auto-mapped: {item}`.
3. **Confirm** — summary `−$45.00 → Groceries · May 07` with editable date and payment method; `Advanced`: link to budget item, note. `Save Transaction` (primary).

**From-item mode** (`Record` on an item card):
Header `From: {item}` + status (`$450 of $600 spent · 75%`, color by %). Amount pre-filled (planned minus spent, or planned), category locked, date today, payment method = item default, budget link on. Warning if it exceeds: `This will exceed the item by $25.` `Confirm $45.00` (one action) or `Edit Details`.

**Feedback (both):** overlay closes, teal `Saved` chip, affected numbers flash teal, sync indicator pulses.

### 3.5 Debt detail (3 variants, same header)
Header: `← All Debts` · name · `DebtKindBadge` · hero `Total outstanding` (color by utilization/progress).

| Variant | Cards |
|---------|-------|
| **credit_card** | Utilization (`CreditLimitBar`: <30 % success, 30–70 % warning, >70 % error; `$3,240 of $10,000 used · 32%`) · Payment schedule (next cut-off and due date with countdown, warning color if <3 days; minimum payment; suggested = full balance, teal) · Terms (APR, grace period, cash advance) · Recent payments (last 5). Action: `Make Payment` → quick entry pre-filled. |
| **bank_loan** | Summary (type, original amount, current balance, `46% paid off` teal bar) · Payment details (installment, next payment, `26 of 60` remaining, estimated payoff date) · This month capital/interest + year-to-date totals · Amortization table (last 3 + next 3 rows, expandable) · Terms (rate, origination, lender, `****4521`). Actions: `Record Payment` (quick entry with capital/interest split), `Edit Loan Terms`. |
| **personal_loan** | Agreement (lender, original, remaining, interest badge `No interest` if 0, agreement note) · Payment plan (`Informal / As agreed`, last payment, history) · Log (dated notes + `Add Note`). Actions: `Record Payment` (amount only), `Mark as Paid in Full` (confirm), `Archive Loan` (danger). Empty: `No payments recorded.` |

### 3.6 Savings
List of accounts with progress bar, goal and estimate; `Add contribution` opens quick entry with `savings_id` set.

## 4. Rules & calculations

### 4.1 Spent and balances
`item.spent` = sum of the item's transactions in the budget period. Debt balance = original − capital payments (bank loan) or − payments (others). Credit card balance is tracked manually from payments and charges entered as transactions with `debt_id`.

### 4.2 Item progress color
`spent/planned`: <80 % success · 80–100 % warning · >100 % error.

### 4.3 Budget health (traffic light)
`planned_total / expected_income`: **<90 %** Healthy (success, `Budget is sustainable.`) · **90–100 %** Tight (warning, `Tight budget. Consider reducing non-essential items.`) · **>100 %** Deficit (error, `Allocations exceed expected income.`). Change animates color in 300 ms.

### 4.4 Amortization
French (fixed-installment) method from `original_amount`, `interest_rate`, `total_installments`. Pure Dart, unit-tested.

## 5. Cross-module

| From → To | Behavior |
|-----------|----------|
| Note → Finance | `/expense [amount]` in the editor opens free quick entry with a link to the note. |
| Finance → Note | Item/transaction `Add note` creates a linked note. |
| Finance → Tasks | Item action `Create task` → recurring task `Pay {item}` due on the item's due day, linked. |
| Finance → Vault | Debt `Link credentials` opens the Vault picker. |
| Dashboard | `Cash Flow` card and finance items due in `Pending Operations`. |
| Palette | `/expense [amount]` · `/budget` (switch active budget) · `/debt [name]` · `/savings [amount]`. |

## 6. Suggested code layout
```
modules/finance/
├── data/          (drift tables, repositories)
├── domain/        (entities, money value object, health + amortization calculators)
└── presentation/  (dashboard, wizard, quick entry, debt detail variants, savings)
```

## 7. Acceptance criteria

1. Money is stored as integer minor units; no `double` in the domain layer.
2. The wizard creates a budget + items atomically; cancelling at any step writes nothing.
3. Free quick entry saves in ≤3 steps; from-item mode saves in 1 action; both update dashboard numbers immediately.
4. Health indicator matches §4.3 thresholds exactly (unit-tested edges: 89.99 %, 90 %, 100 %, 100.01 %).
5. Each debt kind renders its own variant; amortization matches a reference schedule.
6. Card numbers are never stored in Finance (only last 4 digits); full data lives in linked Vault entries.

## 8. Out of scope (v1)
Starter packs · auto-suggest reductions · split transactions · PDF amortization export · statements import · spending-pattern hints ("you usually spend…") · installment tracking inside credit cards · multi-currency conversion (D-014).

*Last updated: 2026-12-07*
