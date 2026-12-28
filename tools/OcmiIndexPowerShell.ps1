#Requires -Version 7.0
using namespace System.Management.Automation.Language

# Inspect syntax only. Never import project modules, invoke commands or
# evaluate an expression (even a nominally constant expression).
function Get-OcmiIndexPowerShell([string]$Path,[string]$Text) {
    $declarations=[Collections.Generic.List[object]]::new()
    $calls=[Collections.Generic.List[object]]::new()
    $errors=[Collections.Generic.List[int]]::new()
    $result=[ordered]@{declarations=@();calls=@();errors=@()}
    # Parser.ParseInput can resolve a using module / assembly before it returns.
    # Err on the side of a text-only file, including ambiguous comment syntax.
    $folded=$Text -replace '`(?:\r?\n)?',''
    $unsafe=[regex]::Match($folded,'(?i)\busing\b(?!\s+(?:(?!(?:module|assembly)\b)[a-z_]\w*\b|\())|\bconfiguration\s+\w+\s*\{')
    if ($unsafe.Success -or $Text.Length -gt 1MB) {
        $result.errors=@(1+([regex]::Matches($folded.Substring(0,$unsafe.Index),'\n')).Count)
        return $result
    }
    $tokens=$null; $issues=$null
    $ast=[Parser]::ParseInput($Text,[ref]$tokens,[ref]$issues)
    if ($issues.Count) {
        foreach ($issue in $issues) { $errors.Add($issue.Extent.StartLineNumber) }
        $result.errors=$errors.ToArray()
        return $result
    }
    # Walk in source order. Keep a simple assignment only in its lexical block.
    # A write with another RHS invalidates the binding. A nested script block
    # cannot establish reads for its caller. No interprocedural value inference.
    $bindings=@{}
    $nodes=$ast.FindAll({
        param($n)
        $n -is [CommandAst] -or $n -is [AssignmentStatementAst] -or
            $n -is [MemberExpressionAst] -or $n -is [FunctionDefinitionAst]
    },$true)
    foreach ($n in $nodes) {
        if ($n -is [FunctionDefinitionAst]) {
            $declarations.Add([ordered]@{name=$n.Name;line=$n.Extent.StartLineNumber;kind='function'})
            continue
        }
        if ($n -is [AssignmentStatementAst]) {
            if ($n.Left -is [VariableExpressionAst]) {
                $bindings.Remove($n.Left.VariablePath.UserPath)
            }
            continue
        }
        if ($n -is [CommandAst]) {
            $head=$n.CommandElements[0]
            $name=$null; $target=$null
            if ($head -is [StringConstantExpressionAst] -and $head.Value -match '^[\p{L}\d_.-]+$') {
                $name=$head.Value
            } elseif ($head -is [ExpandableStringExpressionAst] -and $head.NestedExpressions.Count -eq 1 -and
                $head.NestedExpressions[0] -is [VariableExpressionAst] -and
                $head.NestedExpressions[0].VariablePath.UserPath -eq 'PSScriptRoot' -and
                $head.Value -match '^\$(?:PSScriptRoot|\{PSScriptRoot\})[\\/][\p{L}\d_. /\\-]+\.ps(?:1|m1)$') {
                $target=$head.Value.Replace('\','/')
                $name=[IO.Path]::GetFileName($target)
            }
            $asObject=$false
            foreach ($element in $n.CommandElements) {
                if ($element -is [CommandParameterAst] -and $element.ParameterName -eq 'AsObject' -and
                    (!$element.Argument -or $element.Argument.Extent.Text -eq '$true')) { $asObject=$true }
            }
            $call=[ordered]@{name=$name;target=$target;kind=if($name){'static'}else{'dynamic'}
                line=$n.Extent.StartLineNumber;asObject=$asObject;fields=[Collections.Generic.List[object]]::new()}
            $calls.Add($call)
            $assignment=$n.Parent.Parent
            if ($n.Parent -is [PipelineAst] -and $n.Parent.PipelineElements.Count -eq 1 -and
                $assignment -is [AssignmentStatementAst] -and $assignment.Operator -eq 'Equals' -and
                $assignment.Left -is [VariableExpressionAst] -and $assignment.Left.VariablePath.IsUnqualified) {
                $bindings[$assignment.Left.VariablePath.UserPath]=@{call=$call;block=$assignment.Parent;after=$assignment.Extent.EndOffset}
            }
            continue
        }
        if ($n -is [InvokeMemberExpressionAst] -or $n.Static -or $n.Parent -is [MemberExpressionAst] -or
            ($n.Parent -is [AssignmentStatementAst] -and $n.Parent.Left -eq $n)) { continue }
        $chain=[Collections.Generic.Stack[string]]::new()
        $part=$n
        while ($part -is [MemberExpressionAst] -and $part.Member -is [StringConstantExpressionAst] -and
            $part.Member.Value -match '^[\p{L}_][\p{L}\d_-]*$') {
            $chain.Push($part.Member.Value)
            $part=$part.Expression
        }
        if ($part -isnot [VariableExpressionAst] -or !$part.VariablePath.IsUnqualified -or !$chain.Count) {continue}
        $binding=$bindings[$part.VariablePath.UserPath]
        if (!$binding -or $n.Extent.StartOffset -lt $binding.after) {continue}
        $parent=$n.Parent
        while ($parent -and $parent -ne $binding.block -and $parent -isnot [ScriptBlockAst]) { $parent=$parent.Parent }
        if ($parent -eq $binding.block) {
            $binding.call.fields.Add([ordered]@{name=($chain.ToArray() -join '.');line=$n.Extent.StartLineNumber})
        }
    }
    foreach ($call in $calls) { $call.fields=$call.fields.ToArray() }
    $result.declarations=$declarations.ToArray()
    $result.calls=$calls.ToArray()
    $result
}
