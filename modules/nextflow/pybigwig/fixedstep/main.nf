/*
Copyright (c) 2026 The Hiller Lab at the Senckenberg Gessellschaft für Naturforschung
Distributed under the terms of the Apache License, Version 2.0.
*/

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    PYBIGWIG_FIXEDSTEP — Convert a BigWig to fixedStep (span=1, step=1) form.
    Densifies a (typically sparse/variableStep) BigWig so that every base of
    every chromosome in the sizes file has an explicit entry: missing
    positions and chromosomes absent from the input become 0.0. Chromosome
    names/sizes in the input must match the sizes file exactly.
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

process PYBIGWIG_FIXEDSTEP {
    tag "$meta.id"
    label 'process_medium'

    conda "${moduleDir}/environment.yml"
    container "${ workflow.containerEngine == 'singularity' && !task.ext.singularity_pull_docker_container ?
        'https://depot.galaxyproject.org/singularity/pybigwig:0.3.30--py312hca67b4d_0' :
        'biocontainers/pybigwig:0.3.30--py312hca67b4d_0' }"

    input:
    tuple val(meta), path(bigwig)
    path sizes

    output:
    tuple val(meta), path("${prefix}.bw"), emit: bigwig
    path "versions.yml",                    emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    prefix     = task.ext.prefix ?: "${meta.id}"
    def chunk_size = task.ext.chunk_size ?: 1000000
    """
    cat > fixedstep.py <<-PYEOF
    import os
    import sys

    import numpy as np
    import pyBigWig

    src, dst, sizes_path = sys.argv[1:4]
    chunk_size = int(sys.argv[4]) if len(sys.argv) > 4 else 1000000

    if not getattr(pyBigWig, "numpy", 0):
        sys.exit("pyBigWig was built without numpy support; values(numpy=True) unavailable")

    chroms = {}
    with open(sizes_path) as handle:
        for line in handle:
            fields = line.split()
            if not fields:
                continue
            if len(fields) != 2:
                sys.exit(f"Malformed sizes line (expected 'chrom<TAB>size'): {line.rstrip()}")
            chrom, size = fields
            size = int(size)
            if size <= 0:
                sys.exit(f"Invalid (non-positive) size for {chrom}: {size}")
            if chrom in chroms:
                sys.exit(f"Duplicate chromosome in sizes file: {chrom}")
            chroms[chrom] = size

    tmp_dst = dst + ".tmp"
    with pyBigWig.open(src) as bw_in, pyBigWig.open(tmp_dst, "w") as bw_out:
        input_chroms = bw_in.chroms()

        # Validate chromosome names and sizes against the sizes file
        for chrom, size in input_chroms.items():
            if chroms.get(chrom) != size:
                raise ValueError(
                    f"Chromosome mismatch for {chrom}: input has {size}, "
                    f"sizes file has {chroms.get(chrom)}"
                )

        bw_out.addHeader(list(chroms.items()))

        for chrom, size in chroms.items():
            print(f"{src}: {chrom} ({size:,} bp)", flush=True)

            for start in range(0, size, chunk_size):
                end = min(start + chunk_size, size)
                expected = end - start

                if chrom in input_chroms:
                    values = np.array(
                        bw_in.values(chrom, start, end, numpy=True),
                        dtype=np.float64,
                    )
                    if values.size == 0:
                        values = np.zeros(expected, dtype=np.float64)
                    elif values.size != expected:
                        raise RuntimeError(
                            f"{chrom}:{start}-{end}: expected {expected} values, "
                            f"got {values.size}"
                        )

                    if np.isinf(values).any():
                        raise RuntimeError(
                            f"{chrom}:{start}-{end}: non-finite values in input"
                        )

                    # Missing positions become explicit zeros
                    values[np.isnan(values)] = 0.0
                else:
                    values = np.zeros(expected, dtype=np.float64)

                # Write native fixedStep blocks
                bw_out.addEntries(
                    chrom,
                    start,
                    values=values,
                    span=1,
                    step=1
                )

    os.replace(tmp_dst, dst)
    PYEOF

    python3 fixedstep.py ${bigwig} ${prefix}.bw ${sizes} ${chunk_size}

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        python: \$(python3 --version | sed 's/Python //g')
        pybigwig: \$(python3 -c "import pyBigWig; print(pyBigWig.__version__)")
        numpy: \$(python3 -c "import numpy; print(numpy.__version__)")
    END_VERSIONS
    """

    stub:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    touch ${prefix}.bw

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        python: \$(python3 --version 2>/dev/null | sed 's/Python //g' || echo "stub")
        pybigwig: \$(python3 -c "import pyBigWig; print(pyBigWig.__version__)" 2>/dev/null || echo "stub")
        numpy: \$(python3 -c "import numpy; print(numpy.__version__)" 2>/dev/null || echo "stub")
    END_VERSIONS
    """
}
