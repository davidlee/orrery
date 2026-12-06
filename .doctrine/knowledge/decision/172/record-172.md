# DEC-172: Attributes are a bounded, validated record on the window, written only by merge and never cleared whole in v1

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Size-unit clarification

The user replied "agreed" to "8,192 UTF-8 bytes of the serialized map" during repair verification of SL-015 (RV-061). This assent clarifies the size unit only; it is not acceptance of the design or of the outstanding ordering/error-routing amendments. The caller-visible limit is bytes, not Lisp string length.
