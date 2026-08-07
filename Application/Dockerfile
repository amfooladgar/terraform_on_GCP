FROM python:3-slim
WORKDIR /app
COPY manage.py .
EXPOSE 8080
CMD ["python3", "manage.py", "runserver", "0.0.0.0:8080"]
