
$ErrorActionPreference = "Stop"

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

    return (ConvertTo-Json `
        -InputObject $result.embeddings[0] -Compress)
}

function Execute-Sql {
    param([string]$Sql)

    $Sql | docker exec -i rag-postgres psql `
        -U raguser `
        -d code_intelligence `
        -v ON_ERROR_STOP=1

    if ($LASTEXITCODE -ne 0) {
        throw "Database operation failed"
    }
}

# Step 1: Initialize database table
Execute-Sql @"
CREATE EXTENSION IF NOT EXISTS vector;

CREATE TABLE IF NOT EXISTS vector_test (
    id SERIAL PRIMARY KEY,
    content TEXT NOT NULL,
    embedding VECTOR(768) NOT NULL
);
"@

# Step 2: Sample documents
$documents = @(
    "ASP.NET Core uses dependency injection to manage services.",
    "JWT authentication validates tokens to secure API endpoints.",
    "Cricket is a sport played between two teams."
)

# Step 3: Generate and store embeddings
foreach ($document in $documents) {

    Write-Host "Processing: $document" -ForegroundColor Cyan

    $vector = Get-Embedding "search_document: $document"
    $content = $document.Replace("'", "''")

    Execute-Sql @"
INSERT INTO vector_test (content, embedding)
SELECT '$content', '$vector'::vector
WHERE NOT EXISTS (
    SELECT 1 FROM vector_test
    WHERE content = '$content'
);
"@
}

# Step 4: Ask a question
$question = Read-Host "Enter your search query"

$queryVector = Get-Embedding "search_query: $question"

# Step 5: Retrieve results using cosine similarity
Write-Host "`nSemantic Search Results:" -ForegroundColor Green

Execute-Sql @"
SELECT
    content,
    ROUND(
        (1 - (embedding <=> '$queryVector'::vector))::numeric,
        4
    ) AS similarity
FROM vector_test
ORDER BY embedding <=> '$queryVector'::vector
LIMIT 3;
"@
