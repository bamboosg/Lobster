FROM python:3.13-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY main.py index.html ./
USER nobody
CMD exec gunicorn --bind :$PORT --workers 1 --threads 8 --timeout 60 main:app
