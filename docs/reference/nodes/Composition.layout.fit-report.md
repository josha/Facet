# Composition.layout.fit-report

How a Composition reports regions that do not fit or that hide.

- On a screen larger than a phone, the composition also resolves its
  measured forms for a 358 by 812 and an 812 by 358 phone area. In Studio it
  also uses the areas inside 16 pixels of padding on six more screens: 480 by
  330, 568 by 320, 330 by 480, 360 by 640, 626 by 890 and 820 by 1180. The
  last two have no touch controls. At these areas, a gap that is only short
  does not count.
- The `FacetUnfit` boolean attribute marks a fit failure at the size it has
  now or at one of these areas. The root's `FacetUnfitDetails` StringValue
  names the size, the regions and what each overlaps. A region that opens its
  fullest form in a Popover also fails when that form is wider than the area.
  `Facet.review` reports it as `composition-unfit`.
- The `FacetUnfitGapOnly` attribute is true when the regions are only too
  close and nothing overlaps.
- In Studio, the root's `FacetHiddenDetails` StringValue names each region
  that hides with no "…" mark, now or at those areas, with its size and what
  it is short of. `Facet.review` reports it as `region-hidden`. `FacetUnfit`
  does not count it, because a region can hide on purpose. A region less than
  4 pixels wide or tall is an empty spacer and is not named.

See [Composition.layout.step-down](Composition.layout.step-down.md) for how a
region changes form or hides.
