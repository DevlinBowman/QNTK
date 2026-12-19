# Why a valid declaration can still produce the wrong play

[Current direction](README.md) · [Acceptance cases 14–22](work.md#reliability-pass) · [Authoring manual](declarative-authoring.md)

**Review baseline · 17 December 2026, 948cabf.** The isolated integration suite passed. The following changes to test rulebooks exposed defects beyond the tested combinations. Standard chess did not require these variants to occur during normal play.

## What broke

| Change | Observed failure | Where the meaning was lost |
| --- | --- | --- |
| Give the king a Travel offset of two files. Place a bishop on h1 and give White no castling rights. | e1–g1 also transferred the bishop to f1. The event correctly identified Travel. | The companion transfer inferred castling from kind and displacement after a different rule admitted the move. |
| Declare an amount of 7 and build an unconditional charge of 3. | Required and defaulted integers failed compilation. An optional integer without a default and a numeric choice both passed. | Only checkers with integer bounds produced a checked operand. |
| Return an eligibility test and an unsupported list of steps containing a refusing guard. | The custom move ran. | The parent assembled the fields it recognized and discarded the rest. |
| Enable a rook with two legal ways to reach one square. | The committed input model indexed a missing promotion. The newer working UI compared nil to a number even on pawn preview. Movement choices were labeled P and N. | The route changed the field for every piece. The display interpreted any choice as a promotion. |

## Why we keep finding serious failures

1. **The original examples made different facts coincide.** Every ordinary two-file king move was a castle. Every visible choice used to be a promotion. The next legitimate composition separated those facts. The tests had preserved their coincidence.
2. **The checks end at different boundaries.** A valid constructor proves that a supplied value was acceptable. The installed program must also prove that it used the value. The correct step event can coexist with an unrelated board mutation. A correct headless choice can still break its screen.
3. **Some public contracts are implicit in Lua callbacks.** A vocabulary author must read builders, assembly and presentation to learn what they accept and return. The author can construct a piece without registering it in the board code table. An invalid third-rank advance reports the builder's file without identifying the particular pawn use.
4. **A successful example has been treated as wider evidence than it supplies.** Keep the tested path, consumer and version with every claim. Distinguish a demonstrated fault from a design limitation, such as one public choice per chess move.

## Review a new composition

- Start with the same visible result produced by two different uses. Reverse their order. Change one condition and one consequence independently. Check the entire state delta against the authorized use, including unrelated occupants, grants and history.
- Use the existing Strata application, decision and occurrence wherever it answers the question. Coordinates express geometry. A code or a destination alone cannot authorize a side effect. Derive checks from the actual parameter and operation definitions.
- Preserve offsets as authored data. Validate malformed pairs and duplicate entries at their owner. Different legal uses can share a displacement. When the position matters, check the live predicates. Expose an intentional choice or identify both competing uses. Never select by accidental order.
- Deliberately drop, substitute and repeat an argument or contribution. Require a useful diagnostic at the earliest boundary with enough evidence. Test omission separately from a supplied zero, false or default.
- Follow the same changed definition through a real consumer, preview, late rejection, receipts, undo, save migration and reopening. Check the old save before changing the active format. Repeat with an unrelated game before calling the solution general.

[Prior evidence](evidence.md) records the successful baseline. Keep implementation outcomes there and current status in the work list.
