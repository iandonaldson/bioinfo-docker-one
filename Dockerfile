FROM broadinstitute/gtex_rnaseq:V10

LABEL org.opencontainers.image.title="GTEx RNA-seq Bioinformatics"
LABEL org.opencontainers.image.description="RNA-seq analysis environment based on the Broad Institute GTEx pipeline"
LABEL org.opencontainers.image.source="https://hub.docker.com/r/broadinstitute/gtex_rnaseq"

# Install additional tools useful for interactive development
RUN apt-get update && apt-get install -y --no-install-recommends \
    curl \
    wget \
    git \
    less \
    vim \
    tree \
    procps \
    ca-certificates \
    g++ \
    make \
    && rm -rf /var/lib/apt/lists/*

# Install gffread (built from source; gclib is fetched automatically by the Makefile)
RUN git clone https://github.com/gpertea/gffread /opt/gffread \
    && cd /opt/gffread \
    && make release \
    && ln -s /opt/gffread/gffread /usr/local/bin/gffread

# Create a working directory for analysis
WORKDIR /workspace

# Create standard subdirectories for bioinformatics workflows
RUN mkdir -p \
    /workspace/data/raw \
    /workspace/data/processed \
    /workspace/results \
    /workspace/scripts \
    /workspace/references

# Copy any local scripts into the image
COPY scripts/ /workspace/scripts/

# Set a default entrypoint that keeps the container running interactively
CMD ["/bin/bash"]
