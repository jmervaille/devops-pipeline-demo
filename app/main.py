import os

from fastapi import FastAPI

app = FastAPI(title="devops-pipeline-demo")

VERSION = os.getenv("APP_VERSION", "dev")


@app.get("/")
def root() -> dict:
    return {"message": "Hello from the pipeline!", "version": VERSION}


@app.get("/health")
def health() -> dict:
    return {"status": "ok"}
