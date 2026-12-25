# ScrollHelper

Scrolling setups missing from Blizzard's `ScrollUtil`.

It is not a library: no LibStub and no globals. Each addon gets a private copy through its addon table (`AddonTbl.ScrollHelper`).

**Never reference a host addon from here.**

## Integration

Load it in the TOC before the addon's own files:

```
Libs\wow-utility\Source\ScrollHelper\Include.xml
```

## Horizontal ScrollFrame

`InitHorizontalScrollFrame(scrollFrame, scrollBar)` connects a `ScrollFrame` to a horizontal scroll bar. Blizzard's `ScrollUtil.InitScrollFrameWithScrollBar` only supports vertical scrolling.

1. **Scroll bar:** declare a template in the addon, with the addon's own name. It inherits Blizzard's `HorizontalScrollBarTemplate`. It isn't shipped here, because template names are global.
2. **Scroll frame:** inherit `ScrollFrameTemplate`, and set the `scrollBarTemplate` KeyValue to that template.
3. **Connect them** once, in the `OnLoad` of the parent frame:

    ```lua
    AddonTbl.ScrollHelper.InitHorizontalScrollFrame(self.Scroll, self.Scroll.ScrollBar)
    ```

4. **Anchor the scroll bar** after that. By default Blizzard places it at the side of the scroll frame.

### Behavior

- It replaces the frame's vertical scrolling, so one frame can't scroll both ways.
- The mouse wheel scrolls horizontally.
- One step scrolls by 30, same as Blizzard's default. Change it with `scrollFrame:SetPanExtent(value)`. It applies on the next change of the scroll range.
