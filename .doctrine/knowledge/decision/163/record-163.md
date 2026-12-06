Decided in SL-014 design (inq-7; user assent 2026-12-06). Amends DEC-011's shipped defaults (count taken from the code when it lands). Avoids SL-012's pointer bindings and Super+Shift+Tab (DEC-125), SL-013's planned Super+f and Super+m (DEC-148), and Super+Ctrl+p (toggle-display-power). No new perturbation row: the keymap-root row covers the root bindings; whether shape-mode needs its own row is checked against the existing mode rows in the plan.



Amended by DEC-166 (2026-12-06): shape-mode binds Right/Down (and with Super) to rotate-next, Left/Up to rotate-previous. Correction (2026-12-06): shape-mode does gain its own perturbation row, as inq-8 says; scripts/perturb-defaults.lisp lists each mode keymap by name (resize-mode has a row), so the 'no new perturbation row' sentence above is wrong.



Amended by DEC-168 (2026-12-06): shape-mode eats unbound keys and binds Super+i, Super+Shift+i, Super+period and Super+comma itself; the 'does not eat unbound keys' clause and its rationale above are replaced.