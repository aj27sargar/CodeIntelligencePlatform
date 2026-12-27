
function Get-Embedding {
    param([string]$Text)

    $body = @{
        model = "nomic-embed-text"
        input = $Text
    } | ConvertTo-Json

    $result = Invoke-RestMethod `
        -Uri "http://localhost:11434/api/embed" `
        -Method Post `
        -ContentType "application/json" `
        -Body $body

    if ($result.embeddings[0].Count -ne 768) {
        throw "Invalid embedding dimensions"
    }

    return (ConvertTo-Json -InputObject $result.embeddings[0] -Compress)
}

Get-Embedding "search_document: ASP.NET Core dependency injection"
