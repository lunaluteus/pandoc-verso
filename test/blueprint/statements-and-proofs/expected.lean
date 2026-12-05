import VersoBlueprint
import PandocVerso.Markup

open Verso.Genre Verso.Genre.Manual Informal PandocVerso

#doc (Manual) "notes" =>

:::theorem "thm-1"
{span +«theorem-title»}[*Theorem 1*] Body.
:::

:::proof "thm-1"
{span +«proof-title»}[_Proof._] QED.
:::

:::div "rem-1" +proof +remark
Just a remark.
:::
