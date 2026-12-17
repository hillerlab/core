/*
Copyright (c) 2026 The Hiller Lab at the Senckenberg Gessellschaft für Naturforschung
Distributed under the terms of the Apache License, Version 2.0.
*/

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    IMPORT LOCAL MODULES/SUBWORKFLOWS
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

include { SPLICETRANSFORMER as RUN } from '../../subworkflows/splicetransformer/main.nf'
include { GENOME } from '../../subworkflows/genome/main.nf'

params.fixed_step = false

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    WORKFLOWS
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

workflow SPLICETRANSFORMER {
    main:
      ch_versions = Channel.empty()
      ch_genome = GENOME(params.genome)
      compression = params.compression ? true : false
      fixed_step = params.fixed_step?.toString()?.toBoolean() ?: false

      RUN(
          ch_genome.genome.map { g -> [ [ id: g.baseName ], g ] },
          ch_genome.chrom_sizes,
          compression,
          fixed_step,
          ch_versions
      )

    emit:
      splicetransformer = RUN.out.splicetransformer
      fixed_step        = RUN.out.fixed_step
}

workflow {
    SPLICETRANSFORMER()
}
