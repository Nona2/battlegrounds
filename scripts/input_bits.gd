class_name InputBits
## Bit layout for one player's input on one frame. A whole frame of input is one small int:
## that is what the rollback history stores and what goes over the network.

const LEFT := 1
const RIGHT := 1 << 1
const UP := 1 << 2
const DOWN := 1 << 3
## Melee attack (pad LB).
const ATTACK := 1 << 4
## Hold to block / shield (pad RB).
const BLOCK := 1 << 5
## Dodge dash (pad: click the left stick).
const DODGE := 1 << 6
## The spell menu, on the pad's face buttons. At the top level X / A / B open sorceries /
## creatures / enchantments; inside one, X / A / B cast its three cards and Y goes back up.
## Select screen: A picks a colour, X readies up.
const BTN_X := 1 << 7
const BTN_A := 1 << 8
const BTN_B := 1 << 9
const BTN_Y := 1 << 10
## Face buttons in menu slot order (slot 0 = X, 1 = A, 2 = B).
const SLOT_BUTTONS := [BTN_X, BTN_A, BTN_B]
## Inside a category: previous / next page of cards (pad LT / RT).
const PAGE_L := 1 << 11
const PAGE_R := 1 << 12

const DIRS := LEFT | RIGHT | UP | DOWN


## Opposite directions held together cancel to neutral on that axis.
static func cancel_opposites(mask: int) -> int:
	if (mask & LEFT) != 0 and (mask & RIGHT) != 0:
		mask &= ~(LEFT | RIGHT)
	if (mask & UP) != 0 and (mask & DOWN) != 0:
		mask &= ~(UP | DOWN)
	return mask


## -1, 0 or 1.
static func axis_x(mask: int) -> int:
	return int((mask & RIGHT) != 0) - int((mask & LEFT) != 0)


## -1 (up the screen), 0 or 1 (down the screen).
static func axis_y(mask: int) -> int:
	return int((mask & DOWN) != 0) - int((mask & UP) != 0)


## True only on the frame the button goes down.
static func just_pressed(mask: int, prev_mask: int, bit: int) -> bool:
	return (mask & bit) != 0 and (prev_mask & bit) == 0
