FROM python:3.12-slim

# Sin esto, Python bufferiza stdout y kubectl logs aparece vacío
ENV PYTHONUNBUFFERED=1

WORKDIR /app
COPY app.py .

# /data es donde el PVC de Kubernetes montará el disco persistente.
# El directorio se crea aquí para que exista aunque no haya PVC
# (útil para pruebas locales sin Kubernetes).
RUN mkdir -p /data

EXPOSE 8080

CMD ["python3", "app.py"]
