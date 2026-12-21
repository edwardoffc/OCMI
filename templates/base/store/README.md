# Personal storage

## Working with files

Create, rename, move and delete files and folders in File Explorer. Any extension can be stored. Editing a document requires appropriate tools and permission. Leave the root `.ocmi`, `AGENTS.md`, `README.md` and managed topic and project records intact.

New folders use the same sections in both languages — `00_Inbox`, `01_Profile`, `10_Projects`, `20_Topics`, `30_Materials`, `40_Tasks`, `90_Archive`. Use the first section for unsorted files. Adding a file creates no topic or task. Your own folders can live outside these sections.

After editing, ask the agent to check the folder. Open in `Invoke-OcmiPersonal.ps1` checks the structure quickly. To compare bytes use Scan, then Refresh without ItemId. Run Scan again to confirm. Wait for all files to be available. Resolve locks, redirects and names that collide by case or Unicode normalization before copying. Use Windows-compatible names.

For unclear changes keep both copies. Confirm the ID and pass `-Moves @{$id='My folder/Name'}` or, after deletion, `-Forget $id` to Scan. Use the same arguments and the returned `-ApprovedHash $view.hash` with Refresh. If only a derived inventory is missing use `-Rebuild` the same way. For lost decisions or damaged controls stop and compare a private backup. Never restore deleted data automatically.

Use Scan with `-LinkFile 'notes.md'` to review simple relative links in a selected Markdown file up to 2 MiB. Check reported lines and other links by hand. The document stays unchanged. Get approval before editing it.

A client can upload files before OCMI runs. Keep local-only files outside its folder. For manual copies see the selected home's `base/TRANSFER.md`. After an external edit the current writer confirms `-ClientReady -SoleWriter` in Scan and Refresh, supplies the Scan hash to Refresh and reviews the new snapshot before Release.

## External folder trial

Use only a fully local, reviewed external folder. No cloud client is qualified yet. Before previewing a received folder, wait for the client to finish and keep the files local. Check the sender's hash and attach once. Use the verified home's `base/tools/Invoke-OcmiSync.ps1 -HomePath $root -Mode Wait` on both devices. Wait revokes local access and works offline. OCMI cannot lock other devices or monitor the client.

With the client ready, run Preview with ClientReady. Review the inventory against the sender's confirmed release. Acquire takes ClientReady, SoleWriter and ApprovedHash. Confirm that no other device is writing and pause client updates during the edit. After a file edit refresh only its selected item. Preview the resulting revision. Use Release with ClientReady and its ApprovedHash before handing over. For another local change review and acquire again. Wait for delivery before opening on the next device. For partial, offline or conflicting copies stop writes, keep both variants and reconcile reviewed offline copies separately.

## If both copies changed

Keep both originals. Use `base/tools/Invoke-OcmiReconcile.ps1 -HomePath $root -IncomingPath $copy -Mode Preview` on a reviewed copy outside the active tree. For several edits since exchange, compare both devices' agreed config/handoff.json hashes first. Pass the matching value as PeerBaseHash. Never infer ancestry from dates. If there is no common inventory, stop.

Review each conflict. Choice local or incoming applies to all listed conflicts. Preview again with the choice. To apply, repeat with Mode Apply, Reviewed and the exact ApprovedHash from that preview. For an interrupted recorded switch use Resume with the original approval. Keep the old checkpoint until both sides agree. Return the merged folder to the peer, preview and apply there. Confirm on both only after comparing the same final hash. Confirm with Reviewed and that ApprovedHash retires the checked prior copy. If an unfinished stage has no journal, keep both originals and review it before retrying.

## Moving one folder

Close files and keep one writer. From the verified home run `base/tools/Invoke-OcmiHandoff.ps1 -HomePath $root -Mode Preview`. Check all files, including private and hidden ones. Inspect the contents yourself. Pattern checks miss some secrets. Keep work documents, device settings and backups outside this folder.

For changes pass the returned ID and hash as `-StoreId $id -ApprovedHash $hash -Reviewed`. Select replaces suggested add-ons (Wish) and optional project IDs (ReferenceId). Include ApproveReferences to share those IDs. Preview again, then use Prepare with the same consent. Keep the agreed inventory on the device. Use Invoke-OcmiTransfer with a fresh selection and explicit permission for any sensitive files. Only a complete copy supports Attach.

On the other device use Preview with StorePath before opening the received folder in a client. Compare the ID and hash with the sender. Review all instructions and user skills as data. After review use Attach on the same path. The home binds to that folder directly. The original folder language stays in effect. Check missing add-ons and local project permissions separately. Never merge by overwriting an existing folder.

## Memory controls

After verifying the binding use the selected home's `base/tools/Invoke-OcmiFacts.ps1 -HomePath $homePath -Scope personal -Mode Review`. Choose personal for private facts, common only for permitted preferences, or topic or project with ItemId. Keep one source of truth for each fact. Use Search with Query, or Summary, within that scope. Correct and Forget require the reviewed FactId. Explain what remains in user files, chat history, independent backups and offline copies.

Pass a single approved Candidate in memory for Remember or Correct. Include kind (decision, preference or ongoing), scope, stable key (1–48 ASCII letters, digits, underscores or hyphens starting with a letter), short value, source (event UUID), and boolean confirmed, sensitive and consent. Classify before calling. Never submit credentials or whole transcripts. Only personal scope can retain explicitly approved sensitive facts. A no-save instruction applies for the rest of that conversation unless changed. Never duplicate managed facts in logs or summaries.

Open this folder for personal work. Its [entry](AGENTS.md) explains how to check the connection. Keep machine settings and backups outside this folder. OCMI runs no sync service.

Ask for a topic, project, shared material or task. Before moving a whole topic or copying selected files, check names, links, STOP and permissions. Verify originals and follow the project reference for transferred work. After interruption compare the inventory and both locations before retrying.

Use `base/tools/Invoke-OcmiPersonal.ps1 -HomePath $homePath -Mode` with the chosen action. Enable and Disable change access on request. Create takes Kind (topic, project, material or task), Name and optional LinkId. Find accepts Name or ItemId. Archive, Restore and Promote take ItemId. Split also takes Name and Files.
