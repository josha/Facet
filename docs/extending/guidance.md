# Maintaining guidance and the showcase

This page covers changes to the consumer skills, their design guides and the internal showcase.

For changes to `skills/use-facet`, its linked design guides or `skills/critique-ui`:

- State the user need and the conditions under which the advice applies.
  Separate an API or lifecycle requirement from a design heuristic or example.
- Keep evaluation prompts, expected solutions, screen inventories, scoring
  targets and author time budgets in evaluation material. Do not turn them
  into consumer requirements. An evaluation failure can reveal a real issue;
  document the reusable cause rather than its task-specific answer.
- Check the advice against materially different tasks and one valid case
  where it should not apply. Include text-led, visually quiet and plugin UI
  when relevant. If the advice forces one style or structure, narrow it.
- Keep concrete examples labeled with their assumptions. Sample dimensions,
  game vocabulary and theme assets are not defaults for unrelated projects.
- Review warnings against the brief and actual use. A clean heuristic report
  does not prove visual quality, input behavior or user preference.

The skill's current examples and compact compositions define the authoring workflow. Keep older design chapters as reference, not as a second required reading path.

Record that reasoning in the change description. For behavioral evaluation,
use tasks not used to write the guidance, freeze the candidate before running,
and report failures as well as successes. A task used to revise guidance is
development evidence, not an independent test of the revised guidance.

When evaluating control choice, describe the player task and constraints
without prescribing a control. A brief that requires a particular control
tests its implementation and fit; it does not test whether the author would
choose it. Keep unaided output, internal review repairs and user-directed
changes distinct in the evidence.

## Internal showcase review

Before you add a demo, identify its player task and visible result.
Compare its layout and interaction with the other demos.
If it repeats an existing task, improve the existing demo.
Keep the control catalog in the lab.
Use the showcase to show controls in complete tasks.
Do not add unrelated features only to include more controls.
Keep these instructions in internal Facet development files.
Public documents and the consumer skill explain UI use in games.

Check these interactions:

- Open each contextual menu. Check its text, position, and Close action.
- Open child pages at wide and compact sizes. Check motion and Back.
- Check that the root page has no Back command.
- Enter filter text. Press Clear. Check the full collection and the empty result state.
- For each Sheet, compare DisclosureGroup, Popover, and NavigationStack. Select the control that fits the task.
- Keep theme, input, and device settings available during these checks.
