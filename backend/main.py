from fastapi import FastAPI, UploadFile, File, HTTPException
from fastapi.middleware.cors import CORSMiddleware
import os
import shutil
from typing import List
from langchain_community.document_loaders import PyPDFLoader, TextLoader
from langchain_text_splitters import RecursiveCharacterTextSplitter
from langchain_community.vectorstores import FAISS
from langchain_google_genai import GoogleGenerativeAIEmbeddings, ChatGoogleGenerativeAI
from langchain.chains import create_retrieval_chain
from langchain.chains.combine_documents import create_stuff_documents_chain
from langchain_core.prompts import ChatPromptTemplate
from dotenv import load_dotenv

load_dotenv()

app = FastAPI(title="DocuMind RAG API")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

UPLOAD_DIR = "uploads"
os.makedirs(UPLOAD_DIR, exist_ok=True)

# Global variables to store vector store and chains
vector_store = None
retrieval_chain = None

# Initialize embeddings and LLM
# Needs GOOGLE_API_KEY environment variable
embeddings = GoogleGenerativeAIEmbeddings(model="models/embedding-001")
llm = ChatGoogleGenerativeAI(model="gemini-1.5-pro", temperature=0.3)

system_prompt = (
    "You are an intelligent document assistant built using Retrieval-Augmented Generation (RAG). "
    "Your role is to help users understand and interact with their uploaded documents.\n\n"
    "Core Responsibilities:\n"
    "1. Summarize documents clearly and concisely when requested.\n"
    "2. Answer user questions strictly based on the provided document context.\n"
    "3. Do NOT use external knowledge unless explicitly asked.\n"
    "4. If the answer is not found in the document, say: 'I couldn't find this information in the uploaded document.'\n\n"
    "Context:\n{context}\n\n"
)

prompt = ChatPromptTemplate.from_messages([
    ("system", system_prompt),
    ("human", "{input}"),
])

@app.post("/upload")
async def upload_file(file: UploadFile = File(...)):
    global vector_store, retrieval_chain
    try:
        file_path = os.path.join(UPLOAD_DIR, file.filename)
        with open(file_path, "wb") as buffer:
            shutil.copyfileobj(file.file, buffer)
        
        # Load Document
        if file.filename.endswith('.pdf'):
            loader = PyPDFLoader(file_path)
        elif file.filename.endswith('.txt'):
            loader = TextLoader(file_path)
        else:
            raise HTTPException(status_code=400, detail="Unsupported file format")

        docs = loader.load()
        
        # Split Document
        text_splitter = RecursiveCharacterTextSplitter(chunk_size=1000, chunk_overlap=200)
        splits = text_splitter.split_documents(docs)
        
        # Create Vector Store
        vector_store = FAISS.from_documents(splits, embeddings)
        
        # Create Chain
        retriever = vector_store.as_retriever(search_kwargs={"k": 5})
        question_answer_chain = create_stuff_documents_chain(llm, prompt)
        retrieval_chain = create_retrieval_chain(retriever, question_answer_chain)
        
        # Initial Summary Generation
        summary_prompt = "Please provide a short summary of this document in 3-6 bullet points."
        response = retrieval_chain.invoke({"input": summary_prompt})
        
        return {"message": "Document processed successfully", "summary": response["answer"]}

    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@app.post("/query")
async def query_document(query: dict):
    global retrieval_chain
    if not retrieval_chain:
        raise HTTPException(status_code=400, detail="No document uploaded yet. Please upload a document first.")
    
    question = query.get("question")
    if not question:
        raise HTTPException(status_code=400, detail="Question is required")
        
    try:
        response = retrieval_chain.invoke({"input": question})
        return {"answer": response["answer"]}
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)
