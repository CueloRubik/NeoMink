# Work Queue

Work Queue is a small desktop utility with an entry form and separate open and completed views. It saves tasks under the `work-queue` application ID. Opening it from source or a built artifact uses the same saved queue.

```sh
neomink run --trusted examples/work-queue
neomink build examples/work-queue --name "Work Queue" --id work-queue -o Work-Queue
neomink build examples/work-queue --name "Work Queue" --id work-queue -o Work-Queue-Linux.zip
neomink verify-export Work-Queue-Linux.zip
./Work-Queue/Run-NeoMink
```

Enter a title and select **Add item**. Select an item to complete or reopen it. Tab switches between the form and the list. Use Up and Down to select a row, Enter or Space to change its status, and Left or Right to switch views.

Use **Import** or Ctrl+O to add a UTF-8 text file with one task per line. **Export** or Ctrl+S saves a checklist report. Choose a fresh path for export.
