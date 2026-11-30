# Contribuer à Izanagi

Izanagi accepte les retours, les corrections et les propositions. Le plugin et sa documentation sont écrits en français. Une issue ou une PR en anglais est acceptée.

## Où écrire

- **Une question, une idée encore floue** : les [Discussions](https://github.com/Alextradus/izanagi/discussions).
- **Un bug** : une issue avec le modèle « Bug ». Donne la version du plugin, la commande lancée, ce que tu attendais et ce que tu as vu.
- **Un retour tiré d'un flux** : une issue avec le modèle « Retour de flux ». C'est ce que `/izanagi:retro` rédige quand une leçon concerne le plugin : un constat, une preuve tirée du journal, une piste. La preuve ne cite ni le nom du projet, ni ses chemins, ni son code.
- **Une règle de langage** que la rétrospective a jugée générale : `/izanagi:contribuer <langage>` ouvre la PR pour toi.

## Préparer un clone

Il te faut `gh` connecté, bash 4 ou plus (Git Bash sous Windows, `brew install bash` sous macOS) et Claude Code. Depuis un clone, charge le plugin en place :

```bash
claude --plugin-dir <clone>
```

`/reload-plugins` prend une modification en compte sans relancer la session.

## Faire un changement

Izanagi n'a pas de jalons. Chaque changement passe par une branche et une PR vers `main`. La PR est relue par `/izanagi:jalon convergente`.

- **Commits.** Le titre suit la forme `type: phrase en français`. Les types en usage sont `feat`, `fix`, `docs`, `test`, `refactor` et `chore`.
- **PR.** Le corps suit les quatre titres du modèle : Quoi, Pourquoi, Vérification, Risque. La section Pourquoi lie l'issue traitée (`Closes #N`).
- **Version et changelog.** Ne monte pas la version dans ta PR, et n'écris pas de ligne dans `CHANGELOG.md`. Les deux se font à la sortie de la version, dans une PR `chore: X.Y.Z`. La version suit semver dans `.claude-plugin/plugin.json` et `.claude-plugin/marketplace.json`, avec un tag `vX.Y.Z` par version.

## Vérifier avant de pousser

```bash
claude plugin validate .
```

```bash
bash tests/install.sh && bash tests/check-contract.sh && bash tests/skills.sh && bash tests/state.sh && bash tests/hooks.sh && bash tests/risk.sh && bash tests/tools.sh
```

- `tests/skills.sh` contrôle la structure du plugin : les dix-huit skills, les cinq sous-agents, les outils des relecteurs et l'absence de renvoi à un skill externe obligatoire.
- `tests/state.sh` teste `scripts/state.sh`.
- `tests/hooks.sh` teste les quatre hooks.
- `tests/risk.sh` teste le calcul du niveau de risque.
- `tests/tools.sh` teste les migrations, `status.sh`, `doctor.sh`, `refus.sh`, `mutation.sh`, `historique.sh`, `attendre-ci.sh` et la recherche de secrets de `check.sh`. Sous Windows, il prend plus de dix minutes.

Colle dans la section Vérification de la PR ce que ces commandes ont rendu. Si un test est sauté, par exemple parce que `gitleaks` manque sur ton poste, dis-le.

## Licence

En proposant une contribution, tu acceptes qu'elle soit distribuée sous la licence d'Izanagi, la GNU GPL version 3 ou ultérieure ([LICENSE](LICENSE)).
