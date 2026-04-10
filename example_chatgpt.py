"""
CLIProxyAPI - ChatGPT API 调用示例 (Python)

前提条件:
  1. CLIProxyAPI 服务已启动 (运行 setup.ps1 或手动启动)
  2. 已通过 --codex-login 完成 ChatGPT OAuth 登录
  3. 安装依赖: pip install openai

使用方法:
  python example_chatgpt.py
"""

from openai import OpenAI

# ============================================================
# 配置 - 指向本地 CLIProxyAPI 服务
# ============================================================
client = OpenAI(
    base_url="http://127.0.0.1:8317/v1",
    api_key="sk-cliproxy-chatgpt",  # 与 config.yaml 中的 api-keys 一致
)

# ============================================================
# 示例 1: 基本对话
# ============================================================
print("=" * 50)
print("示例 1: 基本对话")
print("=" * 50)

response = client.chat.completions.create(
    model="gpt-5",  # 可用模型: gpt-5, gpt-5-codex
    messages=[
        {"role": "system", "content": "你是一个有帮助的AI助手。"},
        {"role": "user", "content": "请用三句话介绍人工智能的发展历史。"},
    ],
    max_tokens=500,
)

print(f"模型回复:\n{response.choices[0].message.content}\n")

# ============================================================
# 示例 2: 流式输出 (Streaming)
# ============================================================
print("=" * 50)
print("示例 2: 流式输出")
print("=" * 50)

stream = client.chat.completions.create(
    model="gpt-5",
    messages=[
        {"role": "user", "content": "写一首关于编程的短诗。"},
    ],
    stream=True,
)

print("模型回复: ", end="", flush=True)
for chunk in stream:
    if chunk.choices[0].delta.content:
        print(chunk.choices[0].delta.content, end="", flush=True)
print("\n")

# ============================================================
# 示例 3: 多轮对话
# ============================================================
print("=" * 50)
print("示例 3: 多轮对话")
print("=" * 50)

messages = [
    {"role": "system", "content": "你是一个Python编程专家。"},
    {"role": "user", "content": "什么是装饰器？"},
]

response1 = client.chat.completions.create(
    model="gpt-5",
    messages=messages,
    max_tokens=300,
)

reply1 = response1.choices[0].message.content
print(f"第一轮回复:\n{reply1}\n")

# 追加助手回复和新问题，形成多轮对话
messages.append({"role": "assistant", "content": reply1})
messages.append({"role": "user", "content": "给我一个实际应用的代码示例。"})

response2 = client.chat.completions.create(
    model="gpt-5",
    messages=messages,
    max_tokens=500,
)

print(f"第二轮回复:\n{response2.choices[0].message.content}\n")

print("=" * 50)
print("所有示例执行完成！")
print("=" * 50)
