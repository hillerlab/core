/*
Copyright (c) 2026 The Hiller Lab at the Senckenberg Gessellschaft für Naturforschung
Distributed under the terms of the Apache License, Version 2.0.
*/

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    IMPORT LOCAL MODULES/SUBWORKFLOWS
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

include { SPLICEAI_CHUNK } from '../../modules/nextflow/spliceai/chunk/main.nf'
include { SPLICEAI_PREDICT } from '../../modules/nextflow/spliceai/predict/main.nf'
include { SPLICEAI_PUBLISH } from '../../modules/nextflow/spliceai/publish/main.nf'

include { UCSC_WIGTOBIGWIG as WIGTOBIGWIG_DONOR_PLUS } from '../../modules/nextflow/ucsc/wigtobigwig/main.nf'
include { UCSC_WIGTOBIGWIG as WIGTOBIGWIG_DONOR_MINUS } from '../../modules/nextflow/ucsc/wigtobigwig/main.nf'
include { UCSC_WIGTOBIGWIG as WIGTOBIGWIG_ACCEPTOR_PLUS } from '../../modules/nextflow/ucsc/wigtobigwig/main.nf'
include { UCSC_WIGTOBIGWIG as WIGTOBIGWIG_ACCEPTOR_MINUS } from '../../modules/nextflow/ucsc/wigtobigwig/main.nf'

include { BIGWIGMERGE as BIGWIGMERGE_DONOR_PLUS } from '../../modules/nextflow/bigtools/bigwigmerge/main.nf'
include { BIGWIGMERGE as BIGWIGMERGE_DONOR_MINUS } from '../../modules/nextflow/bigtools/bigwigmerge/main.nf'
include { BIGWIGMERGE as BIGWIGMERGE_ACCEPTOR_PLUS } from '../../modules/nextflow/bigtools/bigwigmerge/main.nf'
include { BIGWIGMERGE as BIGWIGMERGE_ACCEPTOR_MINUS } from '../../modules/nextflow/bigtools/bigwigmerge/main.nf'

include { PYBIGWIG_FIXEDSTEP as FIXEDSTEP_DONOR_PLUS } from '../../modules/nextflow/pybigwig/fixedstep/main.nf'
include { PYBIGWIG_FIXEDSTEP as FIXEDSTEP_DONOR_MINUS } from '../../modules/nextflow/pybigwig/fixedstep/main.nf'
include { PYBIGWIG_FIXEDSTEP as FIXEDSTEP_ACCEPTOR_PLUS } from '../../modules/nextflow/pybigwig/fixedstep/main.nf'
include { PYBIGWIG_FIXEDSTEP as FIXEDSTEP_ACCEPTOR_MINUS } from '../../modules/nextflow/pybigwig/fixedstep/main.nf'
include { PYBIGWIG_FIXEDSTEP_PUBLISH } from '../../modules/nextflow/pybigwig/fixedstep_publish/main.nf'

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    LOCAL SUBWORKFLOWS
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/


workflow SPLICEAI {
    take:
      genome         // channel: [ val(meta), [ genome ] ]
      chromsizes     // channel: [  chromsizes ] 
      compression    // bool
      fixed_step     // bool
      ch_versions    // channel: [ path(version) ]

    main:
      def fixedStep = fixed_step?.toString()?.toBoolean() ?: false
      ch_chunks = Channel.empty()
      ch_fixed_step = Channel.empty()
      SPLICEAI_CHUNK(genome)

      if (compression) {
        SPLICEAI_CHUNK.out.fasta_gz
            .flatMap { 
                meta, fa ->
                def fas = fa instanceof List ? fa : [fa]
                fas.collect { it ->
                    def identifier = it.baseName.replaceFirst(/^tmp\./, '').replaceFirst(/\.fa$/, '')
                    [ [ id: meta.id + '.' + identifier ], it ]
                }
            }
            .set { ch_chunks }
      } else {
        SPLICEAI_CHUNK.out.fasta
            .flatMap { 
                meta, fa ->
                def fas = fa instanceof List ? fa : [fa]
                fas.collect { it ->
                    def identifier = it.baseName.replaceFirst(/^tmp\./, '').replaceFirst(/\.fa$/, '')
                    [ [ id: meta.id + '.' + identifier ], it ]
                }
            }
            .set { ch_chunks }
      }

      SPLICEAI_PREDICT(ch_chunks)

      WIGTOBIGWIG_DONOR_PLUS(SPLICEAI_PREDICT.out.donor_plus, chromsizes)
      WIGTOBIGWIG_DONOR_MINUS(SPLICEAI_PREDICT.out.donor_minus, chromsizes)
      WIGTOBIGWIG_ACCEPTOR_PLUS(SPLICEAI_PREDICT.out.acceptor_plus, chromsizes)
      WIGTOBIGWIG_ACCEPTOR_MINUS(SPLICEAI_PREDICT.out.acceptor_minus, chromsizes)

      BIGWIGMERGE_DONOR_PLUS(
          WIGTOBIGWIG_DONOR_PLUS.out.bigwig
            .map { meta, bigwig -> bigwig }
            .collect()
            .map { bws -> [ [ id : 'donor_plus' ], bws ] },
      )
      BIGWIGMERGE_DONOR_MINUS(
          WIGTOBIGWIG_DONOR_MINUS.out.bigwig
            .map { meta, bigwig -> bigwig }
            .collect()
            .map { bws -> [ [ id : 'donor_minus' ], bws ] },
      )
      BIGWIGMERGE_ACCEPTOR_PLUS(
          WIGTOBIGWIG_ACCEPTOR_PLUS.out.bigwig
            .map { meta, bigwig -> bigwig }
            .collect()
            .map { bws -> [ [ id : 'acceptor_plus' ], bws ] },
      )
      BIGWIGMERGE_ACCEPTOR_MINUS(
          WIGTOBIGWIG_ACCEPTOR_MINUS.out.bigwig
            .map { meta, bigwig -> bigwig }
            .collect()
            .map { bws -> [ [ id : 'acceptor_minus' ], bws ] },
      )

      SPLICEAI_PUBLISH(
          BIGWIGMERGE_DONOR_PLUS.out.bigwig,
          BIGWIGMERGE_DONOR_MINUS.out.bigwig,
          BIGWIGMERGE_ACCEPTOR_PLUS.out.bigwig,
          BIGWIGMERGE_ACCEPTOR_MINUS.out.bigwig,
      )

      if (fixedStep) {
          FIXEDSTEP_DONOR_PLUS(BIGWIGMERGE_DONOR_PLUS.out.bigwig, chromsizes)
          FIXEDSTEP_DONOR_MINUS(BIGWIGMERGE_DONOR_MINUS.out.bigwig, chromsizes)
          FIXEDSTEP_ACCEPTOR_PLUS(BIGWIGMERGE_ACCEPTOR_PLUS.out.bigwig, chromsizes)
          FIXEDSTEP_ACCEPTOR_MINUS(BIGWIGMERGE_ACCEPTOR_MINUS.out.bigwig, chromsizes)

          PYBIGWIG_FIXEDSTEP_PUBLISH(
              FIXEDSTEP_DONOR_PLUS.out.bigwig,
              FIXEDSTEP_DONOR_MINUS.out.bigwig,
              FIXEDSTEP_ACCEPTOR_PLUS.out.bigwig,
              FIXEDSTEP_ACCEPTOR_MINUS.out.bigwig,
          )
          ch_fixed_step = PYBIGWIG_FIXEDSTEP_PUBLISH.out.fixed_step
      }

    emit:
      spliceai   = SPLICEAI_PUBLISH.out.spliceai
      fixed_step = ch_fixed_step
      versions   = ch_versions
}
