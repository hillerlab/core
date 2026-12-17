/*
Copyright (c) 2026 The Hiller Lab at the Senckenberg Gessellschaft für Naturforschung
Distributed under the terms of the Apache License, Version 2.0.
*/

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    PYBIGWIG_FIXEDSTEP_PUBLISH — Collect fixedStep BigWig files.
    Copies the four fixedStep donor/acceptor strand BigWigs into a single
    `fixed_step` output directory, published alongside (not instead of) the
    regular sparse BigWig directory.
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

process PYBIGWIG_FIXEDSTEP_PUBLISH {
    tag "publish"
    label 'process_single'

    input:
    tuple val(meta), path(donor_plus)
    tuple val(meta1), path(donor_minus)
    tuple val(meta2), path(acceptor_plus)
    tuple val(meta3), path(acceptor_minus)

    output:
    path("fixed_step"), emit: fixed_step

    script:
    """
    mkdir -p fixed_step
    cp "${donor_plus}" fixed_step/
    cp "${donor_minus}" fixed_step/
    cp "${acceptor_plus}" fixed_step/
    cp "${acceptor_minus}" fixed_step/
    """

    stub:
    """
    mkdir -p fixed_step
    touch fixed_step/donor_plus.bw fixed_step/donor_minus.bw \\
          fixed_step/acceptor_plus.bw fixed_step/acceptor_minus.bw
    """
}
