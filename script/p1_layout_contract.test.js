"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const test = require("node:test");

const root = path.resolve(__dirname, "..");

function read(rel) {
  return fs.readFileSync(path.join(root, rel), "utf8");
}

test("Meet monogram stacks keep 25-30% overlap and a 2 pt surface ring", () => {
  const source = read("apps/ios-macos/Sources/Shared/LikemindedDesignSystem.swift");
  const size = Number(source.match(/static let avatarSize: CGFloat = ([0-9.]+)/)?.[1]);
  const overlap = Number(source.match(/#else[\s\S]*?static let overlapRatio: CGFloat = ([0-9.]+)/)?.[1]);
  const ring = Number(source.match(/static let ringWidth: CGFloat = ([0-9.]+)/)?.[1]);
  assert.equal(size, 40);
  assert.ok(overlap >= 0.25 && overlap <= 0.3, `overlap ${overlap} is outside 25-30%`);
  assert.equal(ring, 2);
  const visible = size * (1 - overlap);
  assert.ok(visible >= 28, `visible slice ${visible} is too tight for 14 pt initials`);
  assert.match(source, /dynamicTypeSize\.isAccessibilitySize \? 6 : LMAttendeeStackMetrics\.spacing/);
  assert.match(source, /HStack\(spacing: stackSpacing\)/);
  assert.match(source, /stroke\(LMColor\.surface, lineWidth: LMAttendeeStackMetrics\.ringWidth\)/);
  assert.doesNotMatch(source, /HStack\(spacing: -8\)/);
});

test("macOS Meet avatar stack matches the iOS circle diameter and uses 18-22% overlap", () => {
  const source = read("apps/ios-macos/Sources/Shared/LikemindedDesignSystem.swift");
  const meet = read("apps/ios-macos/Sources/LikemindedMac/MacMeetOverviewConceptView.swift");
  const size = Number(source.match(/static let avatarSize: CGFloat = ([0-9.]+)/)?.[1]);
  const overlap = Number(source.match(/#if os\(macOS\)[\s\S]*?static let overlapRatio: CGFloat = ([0-9.]+)/)?.[1]);
  const ring = Number(source.match(/static let ringWidth: CGFloat = ([0-9.]+)/)?.[1]);
  assert.equal(size, 40);
  assert.ok(overlap >= 0.18 && overlap <= 0.22, `macOS overlap ${overlap} is outside 18-22%`);
  assert.equal(ring, 2);
  const visible = size * (1 - overlap);
  assert.ok(visible >= 31, `macOS visible slice ${visible} is too tight for GG`);
  assert.match(meet, /LMAttendeeStack\(names:/);
  assert.doesNotMatch(meet, /HStack\(spacing: -/);
});

test("AX1 tab bar labels stay on a 14 pt floor and do not force intrinsic width", () => {
  const tabBar = read("apps/ios-macos/Sources/LikemindedApp/Views/CustomTabBar.swift");
  const type = read("apps/ios-macos/Sources/Shared/LikemindedTypography.swift");
  assert.match(type, /static var tabLabel: Font \{ \.system\(size: minimumPointSize, weight: \.medium\) \}/);
  assert.match(tabBar, /\.font\(LikemindedTypography\.tabLabel\)/);
  assert.doesNotMatch(tabBar, /fixedSize\(horizontal: true/);
  assert.match(tabBar, /LikemindedTypography\.tabLabel/);
  assert.doesNotMatch(tabBar, /fixedSize\(horizontal: true/);
});

test("Soulmate pending action does not use a truncating long AX1 label", () => {
  const soulmate = read("apps/ios-macos/Sources/LikemindedApp/Views/SoulmateView.swift");
  const secondary = read("apps/ios-macos/Sources/LikemindedApp/Views/Shared/PrototypeComponents.swift");
  assert.match(soulmate, /SecondaryActionButton\(title: "Choose later"/);
  assert.doesNotMatch(soulmate, /Choose after your recent meetup/);
  assert.match(secondary, /\.lineLimit\(2\)/);
});
