
FROM python:3.11-slim

WORKDIR /app

RUN apt-get update && apt-get install -y gcc g++ && rm -rf /var/lib/apt/lists/*

COPY FastAPI_ML/requirements.txt .
RUN pip install -r requirements.txt

COPY .env .env
COPY FastAPI_ML/app ./app
COPY Data/dataset ./Data/dataset
COPY shared ./shared

EXPOSE 8001

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8001"]
