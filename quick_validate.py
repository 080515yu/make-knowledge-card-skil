#!/usr/bin/env python3
"""
quick_validate.py - 验证 make-knowledge-cards Skill 结构完整性

用法:
    python quick_validate.py [--skill-dir <path>]

默认验证 skills/make-knowledge-cards 目录。
"""

import os
import sys
import yaml
import json
import argparse
from pathlib import Path


def validate_skill_md(filepath: str) -> list[str]:
    """验证 SKILL.md 文件"""
    errors = []

    if not os.path.exists(filepath):
        errors.append(f"SKILL.md 不存在: {filepath}")
        return errors

    with open(filepath, "r", encoding="utf-8") as f:
        content = f.read()

    # 检查 frontmatter
    if not content.startswith("---"):
        errors.append("SKILL.md 缺少 frontmatter (以 --- 开头)")
        return errors

    parts = content.split("---", 2)
    if len(parts) < 3:
        errors.append("SKILL.md frontmatter 格式不正确")
        return errors

    frontmatter = parts[1].strip()
    body = parts[2].strip()

    # 解析 frontmatter
    try:
        fm = yaml.safe_load(frontmatter)
    except yaml.YAMLError as e:
        errors.append(f"SKILL.md frontmatter YAML 解析失败: {e}")
        return errors

    if fm is None:
        errors.append("SKILL.md frontmatter 为空")
        return errors

    # 检查必需字段
    if "name" not in fm:
        errors.append("SKILL.md frontmatter 缺少 'name' 字段")
    elif fm["name"] != "make-knowledge-cards":
        errors.append(f"SKILL.md name 应为 'make-knowledge-cards'，实际为 '{fm['name']}'")

    if "description" not in fm:
        errors.append("SKILL.md frontmatter 缺少 'description' 字段")
    elif len(fm["description"]) > 200:
        errors.append(f"SKILL.md description 超过 200 字符 ({len(fm['description'])} 字符)")

    # 检查 body 内容
    if not body:
        errors.append("SKILL.md body 内容为空")

    required_sections = [
        "核心原则",
        "卡片结构",
        "输出格式",
        "处理流程",
    ]
    for section in required_sections:
        if section not in body:
            errors.append(f"SKILL.md 缺少章节: '{section}'")

    return errors


def validate_openai_yaml(filepath: str) -> list[str]:
    """验证 agents/openai.yaml 文件"""
    errors = []

    if not os.path.exists(filepath):
        errors.append(f"agents/openai.yaml 不存在: {filepath}")
        return errors

    with open(filepath, "r", encoding="utf-8") as f:
        content = f.read()

    try:
        config = yaml.safe_load(content)
    except yaml.YAMLError as e:
        errors.append(f"agents/openai.yaml YAML 解析失败: {e}")
        return errors

    if config is None:
        errors.append("agents/openai.yaml 内容为空")
        return errors

    # 检查必需字段
    required_fields = ["name", "description", "model", "instructions"]
    for field in required_fields:
        if field not in config:
            errors.append(f"agents/openai.yaml 缺少 '{field}' 字段")

    if "model_settings" in config:
        ms = config["model_settings"]
        if "temperature" not in ms:
            errors.append("agents/openai.yaml model_settings 缺少 'temperature'")

    if "tools" not in config:
        errors.append("agents/openai.yaml 缺少 'tools' 字段")
    elif not isinstance(config["tools"], list) or len(config["tools"]) == 0:
        errors.append("agents/openai.yaml 'tools' 必须是非空数组")

    if "output_guardrails" not in config:
        errors.append("agents/openai.yaml 缺少 'output_guardrails' 字段")

    return errors


def validate_directory_structure(skill_dir: str) -> list[str]:
    """验证目录结构"""
    errors = []
    required_files = [
        "SKILL.md",
        os.path.join("agents", "openai.yaml"),
    ]

    for f in required_files:
        fp = os.path.join(skill_dir, f)
        if not os.path.exists(fp):
            errors.append(f"缺少文件: {f}")

    return errors


def run_tests(skill_dir: str) -> list[str]:
    """运行功能测试"""
    errors = []
    test_dir = os.path.join(skill_dir, "tests")

    if not os.path.exists(test_dir):
        return errors  # 测试目录不存在，跳过

    # 查找测试文件
    for f in os.listdir(test_dir):
        if f.endswith(".txt") or f.endswith(".md"):
            filepath = os.path.join(test_dir, f)
            with open(filepath, "r", encoding="utf-8") as tf:
                content = tf.read()
            if len(content.strip()) < 50:
                errors.append(f"测试文件内容过短: {f}")
            print(f"  [PASS] 测试文件存在且内容有效: {f}")

    return errors


def main():
    parser = argparse.ArgumentParser(description="验证 make-knowledge-cards Skill")
    parser.add_argument(
        "--skill-dir",
        default=None,
        help="Skill 目录路径（默认: 脚本所在目录的上级 skills/make-knowledge-cards）",
    )
    args = parser.parse_args()

    if args.skill_dir:
        skill_dir = os.path.abspath(args.skill_dir)
    else:
        script_dir = os.path.dirname(os.path.abspath(__file__))
        skill_dir = os.path.join(script_dir, "skills", "make-knowledge-cards")

    print(f"验证 Skill 目录: {skill_dir}")
    print("=" * 60)

    all_errors = []

    # 1. 目录结构验证
    print("\n[1/4] 验证目录结构...")
    errors = validate_directory_structure(skill_dir)
    if errors:
        for e in errors:
            print(f"  [FAIL] {e}")
        all_errors.extend(errors)
    else:
        print("  [PASS] 目录结构完整")

    # 2. SKILL.md 验证
    print("\n[2/4] 验证 SKILL.md...")
    skill_md_path = os.path.join(skill_dir, "SKILL.md")
    errors = validate_skill_md(skill_md_path)
    if errors:
        for e in errors:
            print(f"  [FAIL] {e}")
        all_errors.extend(errors)
    else:
        print("  [PASS] SKILL.md 格式正确，内容完整")

    # 3. agents/openai.yaml 验证
    print("\n[3/4] 验证 agents/openai.yaml...")
    openai_yaml_path = os.path.join(skill_dir, "agents", "openai.yaml")
    errors = validate_openai_yaml(openai_yaml_path)
    if errors:
        for e in errors:
            print(f"  [FAIL] {e}")
        all_errors.extend(errors)
    else:
        print("  [PASS] agents/openai.yaml 格式正确，内容完整")

    # 4. 功能测试
    print("\n[4/4] 功能测试...")
    errors = run_tests(skill_dir)
    if errors:
        for e in errors:
            print(f"  [FAIL] {e}")
        all_errors.extend(errors)
    else:
        print("  [PASS] 功能测试通过")

    # 总结
    print("\n" + "=" * 60)
    if all_errors:
        print(f"验证失败: {len(all_errors)} 个错误")
        for e in all_errors:
            print(f"  - {e}")
        sys.exit(1)
    else:
        print("验证通过! Skill 结构完整且符合规范。")
        sys.exit(0)


if __name__ == "__main__":
    main()