import os
import sys
import time
from pathlib import Path
from google import genai
from google.genai import types
from google.genai.errors import ServerError


def generate_with_fallback(client: genai.Client, prompt: str) -> str:
    models = ["gemini-3.8-flash", "gemini-3.1-pro-preview"]
    max_retries_per_model = 3

    for model_name in models:
        for attempt in range(1, max_retries_per_model + 1):
            try:
                response = client.models.generate_content(
                    model=model_name,
                    contents=prompt,
                    config=types.GenerateContentConfig(
                        temperature=0.2,
                    ),
                )
                text = (response.text or "").strip()
                if text:
                    print(f"Berhasil mendapatkan respons dari model {model_name}.")
                    return text
                raise RuntimeError("Respons Gemini kosong.")
            except ServerError as exc:
                wait_seconds = attempt * 5
                print(
                    f"Model {model_name} sibuk (percobaan {attempt}/{max_retries_per_model}): {exc}. "
                    f"Menunggu {wait_seconds} detik...",
                    file=sys.stderr,
                )
                time.sleep(wait_seconds)
            except Exception as exc:
                print(
                    f"Kesalahan pada {model_name} (percobaan {attempt}/{max_retries_per_model}): {exc}",
                    file=sys.stderr,
                )
                if attempt < max_retries_per_model:
                    time.sleep(attempt * 3)

    raise RuntimeError("Semua percobaan ke Gemini API gagal setelah mencoba daftar model.")


def main():
    api_key = os.environ.get("GEMINI_API_KEY")
    if not api_key:
        print("Error: GEMINI_API_KEY tidak ditemukan.", file=sys.stderr)
        sys.exit(1)

    target_path_str = os.environ.get("TARGET_FILE", "index.html")
    instruction = os.environ.get("INSTRUCTION", "").strip()

    if not instruction:
        print("Error: INSTRUCTION kosong.", file=sys.stderr)
        sys.exit(1)

    target_path = Path(target_path_str)
    if not target_path.exists():
        print(f"Error: File target '{target_path_str}' tidak ditemukan.", file=sys.stderr)
        sys.exit(1)

    original_content = target_path.read_text(encoding="utf-8")

    client = genai.Client(api_key=api_key)

    prompt = f"""
Anda adalah asisten pemrograman untuk proyek SafeCore-OH.
Tugas Anda adalah memperbarui isi berkas `{target_path_str}` sesuai instruksi pengguna.

Aturan ketat:
1. Kembalikan HANYA isi lengkap berkas `{target_path_str}` yang sudah diperbarui.
2. JANGAN membungkus hasil dengan markdown code block seperti ```html atau ```.
3. Pertahankan bagian kode lain yang tidak diminta untuk diubah agar tidak merusak fitur yang sudah ada.
4. Fokus pada aplikasi web berbasis HTML/JS lokal (`localStorage`) dan hapus ketergantungan Supabase jika diminta.

Instruksi perubahan:
{instruction}

Isi berkas saat ini:
{original_content}
""".strip()

    try:
        updated_content = generate_with_fallback(client, prompt)
    except Exception as exc:
        print(f"Error: {exc}", file=sys.stderr)
        sys.exit(1)

    if updated_content.startswith("```"):
        lines = updated_content.splitlines()
        if lines[0].startswith("```"):
            lines = lines[1:]
        if lines and lines[-1].strip() == "```":
            lines = lines[:-1]
        updated_content = "\n".join(lines).strip()

    if not updated_content:
        print("Error: Respons Gemini kosong setelah pembersihan.", file=sys.stderr)
        sys.exit(1)

    target_path.write_text(updated_content + "\n", encoding="utf-8")
    print(f"Berhasil memperbarui {target_path_str}.")


if __name__ == "__main__":
    main()
