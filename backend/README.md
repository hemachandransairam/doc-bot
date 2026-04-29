# DocuMind RAG Backend

This is the Python backend for the DocuMind RAG bot, built using FastAPI, LangChain, and Gemini.

## Setup Instructions

1. **Create a virtual environment:**
```bash
python -m venv venv
venv\Scripts\activate  # On Windows
```

2. **Install dependencies:**
```bash
pip install -r requirements.txt
```

3. **Set up Environment Variables:**
Create a `.env` file in this directory and add your Google Gemini API Key:
```env
GOOGLE_API_KEY=your_google_api_key_here
```

4. **Run the server:**
```bash
uvicorn main:app --reload
```

The API will be available at `http://localhost:8000`.

## Endpoints

- `POST /upload`: Upload a PDF or TXT file to be processed.
- `POST /query`: Send a JSON body `{"question": "your query"}` to ask questions based on the uploaded document.
