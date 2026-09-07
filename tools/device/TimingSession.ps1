function Test-WpeTimingSessionFreshness {
    param(
        [AllowEmptyCollection()][string[]]$Before = @(),
        [AllowEmptyCollection()][string[]]$After = @()
    )
    $pattern = '^t_ms=[0-9]+ process_ms=[0-9]+ event=SESSION_START '
    $previous = @($Before | Where-Object { $_ -match $pattern })
    $current = @($After | Where-Object { $_ -match $pattern })
    if ($current.Count -ne 1) { return $false }
    # A surviving RAM file must not validate a later process or another flavor.
    return $previous -cnotcontains $current[0]
}
