# DEC-194: The restart state is a versioned s-expression file, encoded and decoded by a pure L1 codec separate from the control socket's JSON

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Rule symbols resolve with find-symbol at restore time, which DEC-200 places after the init file has loaded, so user-defined rules are found.