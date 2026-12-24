# Stage 1 installs the dependencies in an isolated virtual environment.
FROM python:3.11-slim@sha256:460ebf263e489b10d56154d7e3f4380623a3dbbb28c1c71d49a0a9766864801d AS builder

COPY app/requirements.txt .
# pip is only needed to install packages, so it is left out of the environment.
RUN python -m venv --without-pip /venv \
    && pip --python /venv/bin/python install --no-cache-dir -r requirements.txt

# Stage 2 is the image that runs in production.
FROM python:3.11-slim@sha256:460ebf263e489b10d56154d7e3f4380623a3dbbb28c1c71d49a0a9766864801d

# Remove the package installers. The app does not use them and they carry known CVEs.
RUN pip uninstall -y setuptools wheel pip \
    && useradd --uid 10001 --create-home appuser

COPY --from=builder /venv /venv
WORKDIR /app
COPY app/ .

# A numeric user lets Kubernetes verify that the container is not root.
USER 10001

ENV PATH=/venv/bin:$PATH PYTHONDONTWRITEBYTECODE=1
EXPOSE 8080

# The slim image has no curl, so Python makes the health request.
HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
    CMD ["python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8080/health', timeout=3)"]

CMD ["gunicorn", "--bind", "0.0.0.0:8080", "--workers", "2", "--timeout", "60", "--no-control-socket", "app:app"]
