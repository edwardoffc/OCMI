#Requires -Version 7.0
# Handoff covers every directory (including empty ones) via the store record.
# Only declared controls are parsed by the caller. User bytes stay opaque.
function Get-OcmiPortableInventory($Root,$Store) {
    $tree=Get-OcmiFolderTree $Root
    $split=Split-OcmiFolderTree $Store $tree
    if (!(Test-OcmiDirectoryList $Store.folders $split.folders) -or
        !(Test-OcmiFileRows $Store.loose $split.loose)) {
        throw 'Folder inventory changed. Run personal Scan and Refresh before transfer.'
    }
    foreach ($item in $Store.items) {
        if (!(Test-OcmiFileRows $item.files $split.items[$item.id])) {
            throw 'Changed file in a registered item. Review and refresh before transfer.'
        }
    }
    foreach ($row in $tree.files.psbase.Values) { $row }
}
