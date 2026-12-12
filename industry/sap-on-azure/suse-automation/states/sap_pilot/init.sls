{% set pilot = pillar['sap_pilot'] %}
{% if grains['host'] != pilot.host %}
reject_wrong_guest:
  test.fail_without_changes:
    - name: The Salt grain hostname must match the selected Azure guest.
{% else %}
{% if pilot.role in ['ascs','ers','pas','aas'] %}
/usr/sap/{{ pilot.sid }}:
  file.directory:
    - makedirs: true
{% endif %}

/etc/sap-automation/host.json:
  file.managed:
    - makedirs: true
    - mode: '0640'
    - contents: |
        {{ pilot | tojson }}

/etc/sap-automation/media.sha256:
  file.managed:
    - mode: '0640'
    - contents: |
{% for file, digest in pilot.media | dictsort %}
        {{ digest }}  {{ file }}
{% endfor %}
    - require:
      - file: /etc/sap-automation/host.json
{% endif %}
