import type { ThreadListLayout } from "@t3tools/client-runtime/state/thread-list";
import { threadOrderAfterMove } from "@t3tools/client-runtime/state/thread-order";
import * as Atom from "effect/reactivity/Atom";
import { Platform } from "nitro-ui-core";

import { t3Platform } from "../../platform/native.ts";
import { appAtomRegistry } from "../../state/registry.ts";
import { impactHaptic } from "../../ui/uikit.ts";

type Orders = ReadonlyMap<string, readonly string[]>;
const file = "thread-group-order.json";
export const groupOrdersAtom = Atom.make<Orders>(new Map()).pipe(Atom.keepAlive);

let writes = Promise.resolve();
let loading: Promise<void> | undefined;

export function loadGroupOrders() {
  if (Platform.OS !== "ios") return;
  loading ??= t3Platform()
    .readDocumentFile(file)
    .then((raw) => {
      if (raw) appAtomRegistry.set(groupOrdersAtom, new Map<string, string[]>(JSON.parse(raw)));
    })
    .catch(() => undefined);
}

export function moveGroupMember(
  layout: ThreadListLayout,
  movedId: string,
  targetId: string,
  placement: "before" | "after",
) {
  const heading = layout.groupHeadings?.find(({ heading }) =>
    heading.threadKeys.includes(movedId),
  )?.heading;
  if (!heading || !heading.threadKeys.includes(targetId)) return;
  const next = threadOrderAfterMove(heading.threadKeys, movedId, { targetId, placement });
  if (!next) return;
  const orders = new Map(appAtomRegistry.get(groupOrdersAtom));
  const previous = orders.get(heading.group.id) ?? [];
  const visible = new Set(next);
  orders.set(heading.group.id, [...next, ...previous.filter((key) => !visible.has(key))]);
  appAtomRegistry.set(groupOrdersAtom, orders);
  impactHaptic();
  writes = writes
    .then(() => t3Platform().writeDocumentFile(file, JSON.stringify([...orders])))
    .catch(() => undefined);
}

// A pinned group also lists unpinned members. Keep pin state on the thread and rail ends on the slot.
export function applyGroupOrders(layout: ThreadListLayout, orders: Orders): ThreadListLayout {
  if (!orders.size || !layout.groupHeadings?.length) return layout;
  const items = [...layout.items];
  const groupHeadings = layout.groupHeadings.map((entry) => {
    const { heading, index } = entry;
    const saved = orders.get(heading.group.id);
    if (!saved || heading.collapsed || heading.threadKeys.length < 2) return entry;
    const rank = new Map(saved.map((key, i) => [key, i]));
    const members = new Map(heading.threadKeys.map((key, i) => [key, items[index + i]!]));
    const threadKeys = [...heading.threadKeys].sort(
      (a, b) => (rank.get(a) ?? Infinity) - (rank.get(b) ?? Infinity),
    );
    threadKeys.forEach((key, i) => {
      const slot = layout.items[index + i]!;
      items[index + i] = {
        ...members.get(key)!,
        outline: slot.outline,
        groupEnd: slot.groupEnd === true,
        isLast: slot.isLast,
      };
    });
    return { ...entry, heading: { ...heading, threadKeys } };
  });
  return { ...layout, items, groupHeadings };
}
