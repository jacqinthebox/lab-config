FROM python:3.13-slim
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
WORKDIR /app
COPY backend/ ./backend/
COPY ui/ ./ui/
USER 65534
EXPOSE 8080
CMD ["python", "backend/main.py"]
