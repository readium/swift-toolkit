//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

/**
 * Tests the snapping of paginated scroll offsets to the page width.
 *
 * The native side can scroll to the initial location before the first
 * `ResizeObserver` callback, one frame after the page renders
 * (https://github.com/readium/swift-toolkit/issues/946).
 */

import { scrollToPosition } from "../src/utils";

// Not needed to snap, and the vendored anchoring doesn't type-check in Jest.
jest.mock("../src/vendor/hypothesis/anchoring/types", () => ({}));
jest.mock("../src/selection", () => ({}));

const pageWidth = 400;
const pageCount = 8;

let scrollToMock: jest.Mock;

beforeEach(() => {
  Object.defineProperty(window, "innerWidth", {
    configurable: true,
    value: pageWidth,
  });
  // jsdom has no layout, nor `document.scrollingElement`.
  const root = document.documentElement;
  Object.defineProperty(document, "scrollingElement", {
    configurable: true,
    value: root,
  });
  Object.defineProperty(root, "scrollWidth", {
    configurable: true,
    value: pageWidth * pageCount,
  });
  scrollToMock = jest.fn();
  root.scrollTo = scrollToMock;
});

afterEach(() => {
  document.documentElement.style.removeProperty("direction");
});

test("scrollToPosition snaps to the page before the first resize callback", () => {
  // The `load` event, and therefore the `ResizeObserver`, hasn't fired yet.
  scrollToPosition(0.504, "ltr", false);

  expect(scrollToMock).toHaveBeenCalledWith({
    left: 4 * pageWidth,
    top: undefined,
    behavior: "instant",
  });
});

test.each(["ltr", "rtl"])(
  "scrollToPosition stops at the last page in %s",
  (dir) => {
    document.documentElement.style.direction = dir;
    scrollToPosition(1, dir, false);

    const lastPage = (pageCount - 1) * pageWidth;
    expect(scrollToMock).toHaveBeenCalledWith({
      left: dir === "rtl" ? -lastPage : lastPage,
      top: undefined,
      behavior: "instant",
    });
  }
);
