import os
import sys
from pathlib import Path
from google import genai
from google.genai import types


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

    response = client.models.generate_content(
        model="gemini-2.5-flash",
        contents=prompt,
        config=types.GenerateContentConfig(
            temperature=0.2,
        ),
    )

    updated_content = (response.text or "").strip()

    if updated_content.startswith("```"):
        lines = updated_content.splitlines()
        if lines[0].startswith("```"):
            lines = lines[1:]
        if lines and lines[-1].strip() == "```":
            lines = lines[:-1]
        updated_content = "\n".join(lines).strip()

    if not updated_content:
        print("Error: Respons Gemini kosong.", file=sys.stderr)
        sys.exit(1)

    target_path.write_text(updated_content + "\n", encoding="utf-8")
    print(f"Berhasil memperbarui {target_path_str}.")


if __name__ == "__main__":
    main()
