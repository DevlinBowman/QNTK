# Concept

A user-defined specification of an object that establishes it as a stable, identifiable entity for QNTK to recognize, reference and consume.

A Concept consists of a **Symbol** and a **Definition**.

- **Symbol** — The designation by which the Concept is referenced.
- **Definition** — The specification that establishes what the Concept is.

The binding of a Symbol to a Definition establishes a **Concept**.

## Rules, Things, Actions and Occurrences

The author defines **Rules**, **Things** and **Actions**. **Occurrences** generally arise from the interplay of those three during play.

These groups organize the vocabulary by purpose. A Concept may belong to multiple classifications.

### Rules

**How does the game work?** Rules establish the game's defaults, recurring procedures and conditions governing play.

- **Timing** — A Concept representing a temporal designation, interval or opportunity.
- **Role** — A Concept representing the contextual capacity in which a subject participates.
- **Relation** — A Concept representing an association between subjects.

### Things

**What exists in the game?** A Thing represents a distinguishable subject. Each instance can hold its own data.

- **Attribute** — A Concept representing a characteristic that qualifies another Concept.
- **Status** — A Concept representing a condition that can be assigned to a subject.
- **Resource** — A Concept representing something whose availability, accumulation or expenditure is governed by the system.
- **Zone** — A Concept representing a designated location or domain of membership.

### Actions

**What can be done in the game?** An Action defines an operation that can be performed.

- **Ability** — A Concept representing a defined composition of behavior that a subject may possess or exercise.

### Occurrences

A [Packet](packet.md) identifies one undertaking of an authored behavior. One application can run repeatedly and each undertaking can produce several occurrences.

**What happened in the game?** An Occurrence is a first-class runtime object. The author can specify what counts as an Event or a Consequence. The system gives each Occurrence its own identity and links it to the play that produced it.

- **Event** — A distinguishable happening in the game.
- **Consequence** — An outcome attributable to an operation or another Occurrence.

## Constituents of a Definition

A Definition may consist of any applicable combination of the following constituents.

| Constituent | Definition |
|---|---|
| **Classification** | The categories to which the Concept belongs, identifying its general nature and purpose. |
| **Structure** | The arrangement of constituent elements that make up the Concept, including their types, organization and cardinality. |
| **Properties** | The characteristics of the Concept that may be specified, stored or derived. |
| **Relationships** | The associations the Concept establishes or maintains with other Concepts. |
| **Constraints** | The requirements and restrictions governing the validity, applicability and use of the Concept. |
| **Behavior** | The computations and effects the Concept performs or prescribes under specified circumstances. |

## Implementation primitives

The constituents of a Definition are expressed through three fundamental computational distinctions.

| Primitive | Definition |
|---|---|
| **Data** | Information that represents the Concept, its constituents or its state. |
| **Computation** | An evaluation that derives information from supplied or accessible data without producing side effects. |
| **Effect** | An operation that produces an observable change within or beyond the system. |

These distinctions describe how a Concept is represented and implemented, independently of its classification.
