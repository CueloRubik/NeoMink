# Workshop Board

Edit `assets/board.json` to change the title or task list. The app displays up to five tasks from `tasks`. Each task has a title, a note, an estimated number of minutes, and a `ready` flag. Use Up and Down to inspect tasks and Escape to quit.

The source uses `mink.loadJson` and JSON Pointer paths such as `/tasks/0/title`, then releases the document after reading the values.
