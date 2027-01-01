# Sami's Blocks

A block coding app for children, written as one Salam page. There are two modes:

- **Talk & Print**: Sami says things, asks questions and keeps answers in boxes.
- **Draw & Move**: Sami is a turtle that draws while it walks.

Tap a block in the toolbox to add it at the end, or drag it to the place where it
should go. Drop it under **Check**, **Repeat** or **Keep Going Until** to put it
inside. Drag a block to move it, drag it to the trash to remove it, and tap it to
change its values. **Play** runs the program one block at a time and **Code**
shows the same program in Salam.

## Run it

The same source builds a web page and a native window. Run these from the root of
the repository:

```sh
salam build kids/main.salam --platform=web --inline --output=kids/dist.html
salam run kids/main.salam --ui=native
```

`kids/dist.html` is one file with everything in it. Open it in a browser.

To run a program copied from the **Code** panel, save it as a `.salam` file. A
drawing program also needs `kids/lib/turtle.salam` next to it. It compiles and
runs, but it only keeps the lines in `turtle.strokes` and shows no window.

## Files

| path               | what                                                                   |
| ------------------ | ---------------------------------------------------------------------- |
| `main.salam`       | the page, and the imports of every file in `stores/`                   |
| `components/`      | one component per file                                                 |
| `stores/`          | the blocks, their layout on the page, dragging, running, sound, labels |
| `lib/turtle.salam` | where the turtle is and the lines it has drawn                         |

Constants of `stores/` are in `constants.salam` and `labels.salam`. Keep new
constants and imports out of the other files there: the compiler moves them to
the front of the program and then reports the order of the rest as an error.
