# quick_validate.ps1
# Validate make-knowledge-cards Skill structure

param(
    [string]$SkillDir = $null
)

$ErrorActionPreference = "Continue"
$script:ErrorCount = 0

function Write-Pass { param([string]$m) Write-Host "  [PASS] $m" -ForegroundColor Green }
function Write-Fail { param([string]$m) Write-Host "  [FAIL] $m" -ForegroundColor Red; $script:ErrorCount++ }
function Write-Info { param([string]$m) Write-Host "  [INFO] $m" -ForegroundColor Yellow }

# Determine skill directory
if (-not $SkillDir) {
    if ($PSScriptRoot) {
        $SkillDir = Join-Path $PSScriptRoot "skills\make-knowledge-cards"
    } else {
        $SkillDir = Join-Path $PWD "skills\make-knowledge-cards"
    }
}

if (-not (Test-Path $SkillDir)) {
    Write-Host "ERROR: Skill directory not found: $SkillDir" -ForegroundColor Red
    exit 1
}

$SkillDir = (Resolve-Path $SkillDir).Path

Write-Host "Validating Skill directory: $SkillDir"
Write-Host ("=" * 60)

# ============================================================
# 1. Directory structure validation
# ============================================================
Write-Host "`n[1/5] Directory structure..."

$requiredFiles = @(
    "SKILL.md",
    "agents\openai.yaml"
)

foreach ($file in $requiredFiles) {
    $fullPath = Join-Path $SkillDir $file
    if (Test-Path $fullPath) {
        Write-Pass "File exists: $file"
    } else {
        Write-Fail "Missing file: $file"
    }
}

# ============================================================
# 2. SKILL.md validation
# ============================================================
Write-Host "`n[2/5] SKILL.md..."

$skillMdPath = Join-Path $SkillDir "SKILL.md"
if (-not (Test-Path $skillMdPath)) {
    Write-Fail "SKILL.md not found"
} else {
    $skillContent = Get-Content $skillMdPath -Raw -Encoding UTF8

    $hasFrontmatter = $skillContent.StartsWith("---")
    if ($hasFrontmatter) {
        Write-Pass "Has frontmatter delimiter"

        $fmMatch = [regex]::Match($skillContent, "---\s*\n(.*?)\n---\s*\n(.*)", [System.Text.RegularExpressions.RegexOptions]::Singleline)
        if ($fmMatch.Success) {
            $frontmatter = $fmMatch.Groups[1].Value
            $body = $fmMatch.Groups[2].Value

            $nameMatch = [regex]::Match($frontmatter, 'name:\s*["'']([^"'']+)["'']')
            if ($nameMatch.Success) {
                $name = $nameMatch.Groups[1].Value
                if ($name -eq "make-knowledge-cards") {
                    Write-Pass "name field correct: $name"
                } else {
                    Write-Fail "name should be 'make-knowledge-cards', got '$name'"
                }
            } else {
                Write-Fail "Missing 'name' field"
            }

            $descMatch = [regex]::Match($frontmatter, 'description:\s*["'']([^"'']+)["'']')
            if ($descMatch.Success) {
                $desc = $descMatch.Groups[1].Value
                if ($desc.Length -le 200) {
                    Write-Pass "description length OK ($($desc.Length) chars)"
                } else {
                    Write-Fail "description exceeds 200 chars ($($desc.Length) chars)"
                }
            } else {
                Write-Fail "Missing 'description' field"
            }

            if ($body.Trim().Length -gt 0) {
                Write-Pass "body content non-empty"
            } else {
                Write-Fail "body content is empty"
            }

            # Check required sections by keyword
            $sectionPatterns = @(
                @("core principles", [regex]::new('[\u539f\u5219]')),
                @("card structure", [regex]::new('[\u5361\u7247\u7ed3\u6784]')),
                @("output formats", [regex]::new('[\u8f93\u51fa\u683c\u5f0f]')),
                @("processing flow", [regex]::new('[\u5904\u7406\u6d41\u7a0b]'))
            )
            foreach ($sp in $sectionPatterns) {
                if ($sp[1].IsMatch($body)) {
                    Write-Pass "Section found: $($sp[0])"
                } else {
                    Write-Fail "Missing section: $($sp[0])"
                }
            }
        } else {
            Write-Fail "SKILL.md frontmatter format incorrect"
        }
    } else {
        Write-Fail "SKILL.md missing frontmatter"
    }
}

# ============================================================
# 3. agents/openai.yaml validation
# ============================================================
Write-Host "`n[3/5] agents/openai.yaml..."

$yamlPath = Join-Path $SkillDir "agents\openai.yaml"
if (-not (Test-Path $yamlPath)) {
    Write-Fail "agents/openai.yaml not found"
} else {
    $yamlContent = Get-Content $yamlPath -Raw -Encoding UTF8

    $yamlFields = @("name:", "description:", "model:", "instructions:", "tools:", "output_guardrails:")
    foreach ($field in $yamlFields) {
        $fieldName = $field.TrimEnd(':')
        if ($yamlContent.Contains($field)) {
            Write-Pass "Field found: $fieldName"
        } else {
            Write-Fail "Missing field: $fieldName"
        }
    }

    if ($yamlContent.Contains("model_settings:")) {
        if ($yamlContent.Contains("temperature:")) {
            Write-Pass "model_settings has temperature"
        } else {
            Write-Fail "model_settings missing temperature"
        }
    }
}

# ============================================================
# 4. Functional tests
# ============================================================
Write-Host "`n[4/5] Functional tests..."

$testDir = Join-Path $SkillDir "tests"
if (Test-Path $testDir) {
    $testFiles = @(Get-ChildItem $testDir -Filter "*.txt" -ErrorAction SilentlyContinue)
    $testFiles += @(Get-ChildItem $testDir -Filter "*.md" -ErrorAction SilentlyContinue)

    if ($testFiles.Count -gt 0) {
        foreach ($tf in $testFiles) {
            $content = Get-Content $tf.FullName -Raw -Encoding UTF8
            if ($content.Trim().Length -ge 50) {
                Write-Pass "Test file valid: $($tf.Name)"
            } else {
                Write-Fail "Test file too short: $($tf.Name)"
            }
        }
    } else {
        Write-Info "tests directory empty, no test files"
    }
} else {
    Write-Info "tests directory not found, skipping"
}

# ============================================================
# 5. Requirements completeness check
# ============================================================
Write-Host "`n[5/5] Requirements completeness..."

$allContent = ""
if ($skillMdPath -and (Test-Path $skillMdPath)) {
    $allContent += Get-Content $skillMdPath -Raw -Encoding UTF8
}
if ($yamlPath -and (Test-Path $yamlPath)) {
    $allContent += Get-Content $yamlPath -Raw -Encoding UTF8
}

# Use regex patterns for Chinese keywords
$reqChecks = @(
    @("one knowledge point per card", '\u4e00\u4e2a\u77e5\u8bc6\u70b9|\u4e00\u5f20\u5361\u7247'),
    @("remove duplicates", '\u53bb\u91cd|\u91cd\u590d|dedup'),
    @("do not modify original content", '\u4fdd\u7559\u539f\u6587|\u4e0d\u5f97\u4fee\u6539'),
    @("info not publicly readable", '\u9690\u79c1|\u672c\u5730|\u4e0d\u4e0a\u4f20'),
    @("HTML/Web output", 'HTML|\u7f51\u9875|html'),
    @("PDF output", 'PDF|pdf'),
    @("Anki output", 'Anki|anki|CSV'),
    @("GUI output", 'GUI|\u56fe\u5f62\u754c\u9762|gui')
)

foreach ($check in $reqChecks) {
    $pattern = $check[1]
    if ($allContent -match $pattern) {
        Write-Pass "Requirement met: $($check[0])"
    } else {
        Write-Fail "Requirement not met: $($check[0])"
    }
}

# ============================================================
# Summary
# ============================================================
Write-Host "`n" + ("=" * 60)
if ($script:ErrorCount -gt 0) {
    Write-Host "Validation FAILED: $script:ErrorCount error(s)" -ForegroundColor Red
    exit 1
} else {
    Write-Host "Validation PASSED! Skill structure is complete and compliant." -ForegroundColor Green
    exit 0
}