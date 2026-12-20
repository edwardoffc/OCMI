# OCMI Sync

Keep only confirmed decisions, preferences and ongoing work. Follow [memory controls](README.md) for scope, review and forgetting. Skip one-off questions, guesses and secrets. Ask before retaining sensitive facts. A no-save request suppresses all automatic memory updates, including new topics and summaries. Deliver any explicitly requested document without recording the conversation.

First verify the selected home. For the default layout, the parent folder with config/home.json is the candidate. Use its verified `base/tools/Invoke-OcmiPersonal.ps1 -HomePath $homePath -StorePath $storePath -Mode Open`. Require verified status and matching current folder. Otherwise skip automatic reads, setup and resumption. The owner may still name a specific file. Never import permissions from a copy.

For a project overview, select only rows with overview true in the verified home’s `config/machine.json`. Pass those projectId values to `base/tools/Get-OcmiOverview.ps1 -HomePath $homePath -ProjectId $ids`. For ready or active items check only current STATE and the linked task for details. For stopped items check only the stop and owner in current STATE. Report unavailable items as unknown and offer a retry on request. Never resume work or write a summary to disk.

Find one relevant topic or personal project with the same tool and `-Mode Find -Name $name`. Clarify ambiguous names. For new ongoing work use `-Mode Create -Kind topic -Name $name`. Create projects only on request. Read the selected item's rules and continuation, honoring STOP. Keep editable results in that folder. For an editable file with no existing subject, create a topic with a short descriptive name unless saving is forbidden. When opened inside a topic or project, use that item.

For deliverables consult the selected home's `base/skills/README.md` and use `base/tools/Invoke-OcmiLibrary.ps1 -HomePath $homePath -PersonalItemId $itemId -Mode List -Brief`. Verify the relevant add-on before opening its workflow. After changing material run the personal tool with `-Mode Refresh -ItemId $itemId`. If disabled, state the limitation and use an available permitted editor.
