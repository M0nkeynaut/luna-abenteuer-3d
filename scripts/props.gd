extends RefCounted
## Physik-Ebenen (Bitwerte) fuer alle Skripte.

const WORLD := 1      # Waende, Boden, Moebel
const LUNA := 2
const ENEMY := 4      # Windeln
const STOOL := 8      # Hocker
const DOOR := 16      # Tueren (verdecken die Sicht)
const GATE := 32      # Treppengitter (durchsichtig)

## Was Mama und Papa die Sicht verdeckt
const SIGHT := WORLD | DOOR
