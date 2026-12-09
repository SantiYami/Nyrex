// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Centralized mock data for Stage 2 UI development.
///
/// All values mirror the JSX prototype's `data.js` file.
/// This file will be replaced by real data from local SQLite
/// once each module's domain/data layers are wired up.
library;

import 'package:flutter/material.dart';

// ---------------------------------------------------------------------------
// Finance — Mock
// ---------------------------------------------------------------------------

class MockBudgetItem {
  const MockBudgetItem({
    required this.label,
    required this.spent,
    required this.limit,
    required this.icon,
  });

  final String label;
  final double spent;
  final double limit;
  final IconData icon;
}

class MockSavingsGoal {
  const MockSavingsGoal({
    required this.label,
    required this.current,
    required this.target,
    required this.icon,
  });

  final String label;
  final double current;
  final double target;
  final IconData icon;
}

class MockDebt {
  const MockDebt({
    required this.label,
    required this.balance,
    required this.apr,
    required this.minPayment,
  });

  final String label;
  final double balance;
  final double apr;
  final double minPayment;
}

const kMockBudgetItems = [
  MockBudgetItem(
    label: 'Groceries',
    spent: 287,
    limit: 400,
    icon: Icons.shopping_cart_outlined,
  ),
  MockBudgetItem(
    label: 'Subscriptions',
    spent: 64,
    limit: 80,
    icon: Icons.subscriptions_outlined,
  ),
  MockBudgetItem(
    label: 'Transport',
    spent: 112,
    limit: 150,
    icon: Icons.directions_car_outlined,
  ),
  MockBudgetItem(
    label: 'Dining Out',
    spent: 95,
    limit: 120,
    icon: Icons.restaurant_outlined,
  ),
];

const kMockSavingsGoals = [
  MockSavingsGoal(
    label: 'Emergency Fund',
    current: 8400,
    target: 15000,
    icon: Icons.shield_outlined,
  ),
  MockSavingsGoal(
    label: 'Vacation',
    current: 2100,
    target: 5000,
    icon: Icons.flight_outlined,
  ),
  MockSavingsGoal(
    label: 'New Laptop',
    current: 1850,
    target: 2500,
    icon: Icons.laptop_outlined,
  ),
];

const kMockDebts = [
  MockDebt(label: 'Student Loan', balance: 18420, apr: 5.5, minPayment: 285),
  MockDebt(label: 'Credit Card', balance: 2340, apr: 19.9, minPayment: 65),
];

// ---------------------------------------------------------------------------
// Cash Flow — Sparkline points (last 7 days)
// ---------------------------------------------------------------------------

const kMockCashFlowPoints = [
  4200.0,
  3800.0,
  4100.0,
  3950.0,
  4400.0,
  4150.0,
  4680.0,
];
const kMockCashFlowLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

// ---------------------------------------------------------------------------
// Notes — Mock
// ---------------------------------------------------------------------------

class MockNote {
  const MockNote({
    required this.title,
    required this.folder,
    this.isPinned = false,
    this.previewLine = '',
    this.updatedLabel = '',
  });

  final String title;
  final String folder;
  final bool isPinned;
  final String previewLine;
  final String updatedLabel;
}

const kMockNotes = [
  MockNote(
    title: 'Architecture / Nyrex sync layer',
    folder: 'Nyrex',
    isPinned: true,
    previewLine: 'CRDT-based conflict resolution with event log...',
    updatedLabel: '2h ago',
  ),
  MockNote(
    title: 'API design decisions',
    folder: 'Nyrex',
    isPinned: true,
    previewLine: 'REST vs gRPC comparison for mobile clients...',
    updatedLabel: '5h ago',
  ),
  MockNote(
    title: 'Daily standup — May 7',
    folder: 'Daily',
    previewLine: 'Blocked on auth token refresh. Sync tests pass...',
    updatedLabel: '1d ago',
  ),
  MockNote(
    title: 'K8s cluster setup notes',
    folder: 'Infra',
    previewLine: 'Using k3s for staging, Terraform for prod...',
    updatedLabel: '3d ago',
  ),
  MockNote(
    title: 'Reading: Designing Data-Intensive Apps',
    folder: 'Reading',
    previewLine: 'Ch.5 — Replication models and consistency...',
    updatedLabel: '1w ago',
  ),
  MockNote(
    title: 'Personal journal — April review',
    folder: 'Personal',
    previewLine: 'Goals progress, habit tracker review...',
    updatedLabel: '2w ago',
  ),
  MockNote(
    title: 'Encryption protocol spec',
    folder: 'Nyrex',
    previewLine: 'AES-256-GCM envelope format, key derivation...',
    updatedLabel: '3d ago',
  ),
];

// ---------------------------------------------------------------------------
// Vault — Mock entries
// ---------------------------------------------------------------------------

class MockVaultEntry {
  const MockVaultEntry({
    required this.name,
    required this.url,
    required this.kind,
    this.username = '',
    this.isCritical = false,
    this.tags = const [],
    this.faviconAbbrev = '',
  });

  final String name;
  final String url;
  final String kind;
  final String username;
  final bool isCritical;
  final List<String> tags;
  final String faviconAbbrev;
}

const kMockVaultEntries = [
  MockVaultEntry(
    name: 'GitHub',
    url: 'github.com',
    kind: 'Login',
    username: 'devon@nyrex.dev',
    isCritical: true,
    tags: ['#critical', '#code'],
    faviconAbbrev: 'GH',
  ),
  MockVaultEntry(
    name: 'AWS Console',
    url: 'console.aws.amazon.com',
    kind: 'Login',
    username: 'admin@nyrex.dev',
    isCritical: true,
    tags: ['#critical', '#infra'],
    faviconAbbrev: 'AW',
  ),
  MockVaultEntry(
    name: 'Cloudflare',
    url: 'dash.cloudflare.com',
    kind: 'Login',
    username: 'devon@nyrex.dev',
    tags: ['#infra'],
    faviconAbbrev: 'CF',
  ),
  MockVaultEntry(
    name: 'Figma',
    url: 'figma.com',
    kind: 'SSO',
    username: 'devon@nyrex.dev',
    tags: ['#work'],
    faviconAbbrev: 'FG',
  ),
  MockVaultEntry(
    name: 'Stripe Dashboard',
    url: 'dashboard.stripe.com',
    kind: 'Login',
    username: 'finance@nyrex.dev',
    isCritical: true,
    tags: ['#critical', '#finance'],
    faviconAbbrev: 'ST',
  ),
  MockVaultEntry(
    name: 'Personal Visa ••4827',
    url: '',
    kind: 'Card',
    tags: ['#finance'],
    faviconAbbrev: '💳',
  ),
  MockVaultEntry(
    name: 'SSH Key — prod-server',
    url: '',
    kind: 'Secure Note',
    tags: ['#infra', '#critical'],
    faviconAbbrev: '🔑',
  ),
  MockVaultEntry(
    name: 'Google Workspace',
    url: 'workspace.google.com',
    kind: 'SSO',
    username: 'devon@nyrex.dev',
    tags: ['#work'],
    faviconAbbrev: 'GW',
  ),
];

// ---------------------------------------------------------------------------
// Home Dashboard — Agenda mock
// ---------------------------------------------------------------------------

class MockAgendaItem {
  const MockAgendaItem({
    required this.time,
    required this.title,
    required this.type,
  });

  final String time;
  final String title;
  final String type; // 'meeting', 'focus', 'deadline'
}

const kMockAgenda = [
  MockAgendaItem(time: '09:00', title: 'Daily standup', type: 'meeting'),
  MockAgendaItem(
    time: '10:00 – 12:00',
    title: 'Deep work — sync engine',
    type: 'focus',
  ),
  MockAgendaItem(
    time: '13:00',
    title: 'Design review with team',
    type: 'meeting',
  ),
  MockAgendaItem(
    time: '14:30',
    title: 'PR deadline — drift migration',
    type: 'deadline',
  ),
  MockAgendaItem(
    time: '15:00 – 17:00',
    title: 'Deep work — vault UI',
    type: 'focus',
  ),
  MockAgendaItem(time: '17:30', title: '1:1 with Alex', type: 'meeting'),
];
